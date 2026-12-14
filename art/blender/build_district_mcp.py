"""用独立的 Blender 实例和 MCP 标准输入输出客户端重建城郊资产。"""
import argparse
import asyncio
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client


async def build(blender, server, collection):
    folder = Path(__file__).resolve().parent
    architecture = collection in ("street", "quarter", "survivors", "neighbours", "refuge", "story")
    mesh_dir = folder.parents[1] / "mobile" / "assets" / ("street/models" if architecture else "district")
    mesh_dir.mkdir(parents=True, exist_ok=True)
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    init = (
        "import bpy, blender_mcp; "
        "prefs=getattr(bpy.context.preferences.addons.get('blender_mcp'),'preferences',None); "
        "setattr(prefs,'auto_start_server',False) if prefs is not None and hasattr(prefs,'auto_start_server') else None; "
        "bpy.context.scene.name='EmberWorkshop'; "
        f"bpy.types.blendermcp_server=blender_mcp.BlenderMCPServer(host='127.0.0.1',port={port}); "
        "bpy.types.blendermcp_server.start()"
    )
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    env = dict(os.environ, BLENDER_HOST="127.0.0.1", BLENDER_PORT=str(port),
               BLENDER_MCP_DISABLE_TELEMETRY="true", PYTHONUTF8="1")
    with tempfile.TemporaryFile() as blender_log:
        process = subprocess.Popen([blender, "--factory-startup", "--addons", "blender_mcp",
                                    "--python-expr", init], stdout=blender_log, stderr=blender_log,
                                   startupinfo=startup, env=env)
        try:
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    raise RuntimeError("Blender 启动失败")
                try:
                    with socket.create_connection(("127.0.0.1", port), timeout=.25):
                        break
                except OSError:
                    await asyncio.sleep(.35)
            else:
                raise TimeoutError("Blender 插件未监听本机端口")
            params = StdioServerParameters(command=server, env=env)
            async with stdio_client(params) as (read, write):
                async with ClientSession(read, write) as session:
                    await session.initialize()
                    async def call(name, **arguments):
                        response = await session.call_tool(name, arguments)
                        message = "\n".join(getattr(item, "text", "") for item in response.content)
                        if response.isError:
                            raise RuntimeError(message)
                        return message
                    before = await call("get_scene_info", user_prompt="确认余烬专用建模场景")
                    if "EmberWorkshop" not in before:
                        raise RuntimeError(before[:800])
                    print("MCP_SCENE_CONNECTED", flush=True)
                    blend_file = folder / (collection+".blend")
                    code = "EXPORT_DIR = " + repr(str(mesh_dir)) + "\nBLEND_FILE = " + repr(str(blend_file)) + "\n"
                    scripts = ["street_mesh.py", "street_architecture.py", "street_figures.py"] if architecture else ["district_models.py"]
                    if collection=="quarter":
                        scripts=["street_mesh.py", "quarter_models.py"]
                    if collection=="story":
                        scripts=["street_mesh.py", "story_models.py"]
                    if collection=="refuge":
                        scripts=["street_mesh.py", "refuge_models.py"]
                    if collection=="neighbours":
                        scripts=["street_mesh.py", "neighbour_models.py"]
                    if collection=="survivors":
                        scripts=["bind_survivors.py"]
                    code += "\n".join((folder / name).read_text(encoding="utf-8") for name in scripts)
                    result = await call("execute_blender_code", code=code, user_prompt="制作并导出余烬手游的城郊模型")
                    if "EMBER_MODELS_READY" not in result:
                        raise RuntimeError(result[-3000:])
                    after = await call("get_scene_info", user_prompt="复核生成后的建模场景")
                    if "EmberWorkshop" not in after:
                        raise RuntimeError(after[:800])
                    print(result[-320:], flush=True)
                    print("MCP_READBACK_OK", flush=True)
        finally:
            process.terminate()
            process.wait(timeout=15)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--blender", required=True)
    parser.add_argument("--server", default=shutil.which("blender-mcp"))
    parser.add_argument("--collection", choices=["district", "street", "survivors", "quarter", "neighbours", "refuge", "story"], default="district")
    args = parser.parse_args()
    asyncio.run(build(args.blender, args.server, args.collection))
