// 键鼠输入：边沿触发只在本帧有效
export class Input {
  constructor(canvas) {
    this.canvas = canvas;
    this.keys = new Set();
    this.mouse = { x: 0, y: 0, down: false };
    this.attackPressed = false;
    this.interactPressed = false;
    this.dodgePressed = false;
    this.use1Pressed = false;
    this.use2Pressed = false;
    this.flashPressed = false;
    this.soundVizPressed = false;
    this.pausePressed = false;
    this.restartPressed = false;
    this.anyKey = false;

    window.addEventListener('keydown', (e) => {
      if (['Tab', 'Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) e.preventDefault();
      if (!this.keys.has(e.code)) {
        if (e.code === 'KeyE') this.interactPressed = true;
        if (e.code === 'Space') this.dodgePressed = true;
        if (e.code === 'Digit1') this.use1Pressed = true;
        if (e.code === 'Digit2') this.use2Pressed = true;
        if (e.code === 'KeyF') this.flashPressed = true;
        if (e.code === 'KeyV') this.soundVizPressed = true;
        if (e.code === 'Escape') this.pausePressed = true;
        if (e.code === 'KeyR') this.restartPressed = true;
        this.anyKey = true;
      }
      this.keys.add(e.code);
    });

    window.addEventListener('keyup', (e) => this.keys.delete(e.code));
    window.addEventListener('blur', () => this.keys.clear());

    canvas.addEventListener('mousemove', (e) => {
      const rect = canvas.getBoundingClientRect();
      this.mouse.x = (e.clientX - rect.left) * (canvas.width / rect.width);
      this.mouse.y = (e.clientY - rect.top) * (canvas.height / rect.height);
    });

    canvas.addEventListener('mousedown', (e) => {
      if (e.button === 0) {
        this.mouse.down = true;
        this.attackPressed = true;
      }
    });
    window.addEventListener('mouseup', (e) => {
      if (e.button === 0) this.mouse.down = false;
    });
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  snapshot() {
    let mx = 0;
    let my = 0;
    if (this.keys.has('KeyA') || this.keys.has('ArrowLeft')) mx -= 1;
    if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) mx += 1;
    if (this.keys.has('KeyW') || this.keys.has('ArrowUp')) my -= 1;
    if (this.keys.has('KeyS') || this.keys.has('ArrowDown')) my += 1;

    const snap = {
      moveX: mx,
      moveY: my,
      aimX: this.mouse.x,
      aimY: this.mouse.y,
      sprint: this.keys.has('ShiftLeft') || this.keys.has('ShiftRight'),
      crouch: this.keys.has('ControlLeft') || this.keys.has('ControlRight') || this.keys.has('KeyC'),
      dodge: this.dodgePressed,
      attackPressed: this.attackPressed,
      interact: this.interactPressed,
      use1: this.use1Pressed,
      use2: this.use2Pressed,
      flash: this.flashPressed,
      soundViz: this.soundVizPressed,
      pause: this.pausePressed,
      restart: this.restartPressed
    };
    this.attackPressed = false;
    this.interactPressed = false;
    this.dodgePressed = false;
    this.use1Pressed = false;
    this.use2Pressed = false;
    this.flashPressed = false;
    this.soundVizPressed = false;
    this.pausePressed = false;
    this.restartPressed = false;
    this.anyKey = false;
    return snap;
  }
}
