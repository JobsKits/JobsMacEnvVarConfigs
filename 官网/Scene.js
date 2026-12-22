import * as T from 'three'
import { RoundedBoxGeometry } from './Vendor/RoundedBoxGeometry.js'

const canvas = document.querySelector('.viewer canvas')
const holder = canvas.parentElement
// Keep the transparent product render in place until WebGL has drawn a frame.
const context = canvas.getContext('webgl2', { alpha:true, antialias:true, preserveDrawingBuffer:true })
if (context) mountScene()

function mountScene() {
  const renderer = new T.WebGLRenderer({ canvas, context })
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2))
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFSoftShadowMap
  const scene = new T.Scene()
  const camera = new T.OrthographicCamera(-4, 4, 3, -3, .1, 60)
  camera.position.set(0, 0, 15)
  const model = new T.Group()
  scene.add(model, new T.HemisphereLight(0xfffaff, 0x96a0be, 1.74))
  const studio = (x, y, z, color, strength) => {
    const light = new T.DirectionalLight(color, strength)
    light.position.set(x, y, z)
    scene.add(light)
    return light
  }
  const key = studio(-4, 7, 6, 0xfff2df, 2.1)
  key.castShadow = true
  Object.assign(key.shadow.camera, { left:-5, right:5, top:5, bottom:-5, near:.5, far:23 })
  key.shadow.mapSize.set(1024, 1024)
  key.shadow.normalBias = .017
  key.shadow.bias = -.00018
  studio(4, 2, 4, 0xc6eaff, .84)
  studio(2, 3, -5, 0xc9dfff, 3.5)

  const pi = Math.PI
  const ink = 0x152338, pearl = 0xfffdf2, metal = 0xaabbcd
  const paint = new Map()
  function mesh(parent, geometry, color, x, y, z) {
    if (!paint.has(color)) {
      const chrome = color === metal
      paint.set(color, new T.MeshStandardMaterial({
        color, metalness:chrome ? .54 : .08, roughness:chrome ? .27 : .39
      }))
    }
    const part = new T.Mesh(geometry, paint.get(color))
    part.position.set(x, y, z)
    part.castShadow = part.receiveShadow = true
    parent.add(part)
    return part
  }
  function group(parent, x, y, z) {
    const part = new T.Group()
    parent.add(part)
    part.position.set(x, y, z)
    return part
  }
  function box(parent, c, x, y, z, w, h, d, r = .055) {
    return mesh(parent, new RoundedBoxGeometry(w, h, d, 3, r), c, x, y, z)
  }
  function disk(parent, c, x, y, z, radius, depth) {
    const part = mesh(parent, new T.CylinderGeometry(radius, radius, depth, 56), c, x, y, z)
    part.rotation.x = pi / 2
    return part
  }
  function cable(parent, c, radius, points) {
    const path = new T.CatmullRomCurve3(points.map(p => new T.Vector3(...p)))
    return mesh(parent, new T.TubeGeometry(path, 56, radius, 12), c, 0, 0, 0)
  }

  // A portable command environment, shown as a one-piece terminal and its keyboard.
  const pitch = .26, yaw = -.42, roll = -.025, view = 3.52
  const mint = 0x76dfbf, forest = 0x12605a, ivory = 0xf6f3da
  const monitor = group(model, -.3, .36, -.54)
  box(monitor, forest, 0, -1.88, 0, 3.56, .41, 2.09, .17)
  box(monitor, 0x80bda8, 0, -1.65, 0, 3.86, .43, 2.2, .16)
  box(monitor, mint, 0, .11, -.21, 4.22, 3.76, 2.32, .36)
  box(monitor, forest, 0, .1, .68, 4.23, 3.67, .42, .19)
  box(monitor, ivory, 0, .12, 1, 4.32, 3.84, .66, .32)
  box(monitor, 0xb2bdac, 0, .35, 1.31, 3.86, 2.85, .21, .13)
  box(monitor, ink, 0, .35, 1.36, 3.74, 2.73, .32, .16)

  // Keep the prompt sharp at all zoom levels without requiring a font download.
  const display = document.createElement('canvas')
  display.width = 960
  display.height = 660
  const ctx = display.getContext('2d')
  const texture = new T.CanvasTexture(display)
  texture.colorSpace = T.SRGBColorSpace
  const screen = new T.Mesh(new T.PlaneGeometry(3.48, 2.45), new T.MeshBasicMaterial({ map:texture }))
  screen.position.set(0, .35, 1.522)
  monitor.add(screen)
  function message(index) {
    const command = ['config','jshot','codemap'][index] || 'list'
    const samples = [
      ['install', 'update', 'config'], ['jshot', 'jrecord', 'merge'],
      ['frun', 'codemap', 'simios']
    ]
    const gradient = ctx.createRadialGradient(445, 300, 10, 470, 330, 570)
    gradient.addColorStop(0, '#134546')
    gradient.addColorStop(1, '#102536')
    ctx.fillStyle = gradient
    ctx.fillRect(0, 0, 960, 660)
    ctx.font = 'bold 112px Menlo, monospace'
    ctx.fillStyle = '#66ffd3'
    ctx.fillText('>', 55, 156)
    ctx.fillStyle = '#ecfff9'
    ctx.fillText(command, 158, 156)
    ctx.fillStyle = '#91ffcf'
    ctx.fillRect(171 + ctx.measureText(command).width, 61, 49, 103)
    const lines = samples[index] || ['install','jshot','frun']
    lines.forEach((text, i) => {
      ctx.fillStyle = ['#78f1ca','#ffd974','#84cdf9'][i]
      ctx.font = 'bold 85px Menlo, monospace'
      ctx.fillText(text, 119, 306 + 128*i)
      ctx.fillRect(55, 265 + 128*i, 28, 28)
    })
    ctx.fillStyle = 'rgba(0, 0, 20, .08)'
    for (let i=0; i<660; i+=7) ctx.fillRect(0, i, 960, 2)
    texture.needsUpdate = true
  }
  message(-1)
  // Recessed drive, status lamps and the side ventilation openings.
  box(monitor, ink, .92, -1.37, 1.333, 1.55, .13, .045)
  box(monitor, 0x738478, .89, -1.4, 1.368, 1.05, .035, .03)
  for (let i=0; i<3; i++) disk(monitor, [forest, mint, 0xffb24d][i], -1.57 + .22*i, -1.36, 1.36, .078, .065)
  for (const x of [-2.108,2.108]) {
    for (let i=0; i<8; i++) box(monitor, forest, x, .32, -.95+.177*i, .04, 1.39, .075, .025)
  }
  for (let i=0; i<8; i++) box(monitor, forest, -.86+.24*i, 1.989, -.48, .095, .018, .79)
  cable(model, forest, .069, [[1.52,-1.43,-.52],[2.68,-1.12,-.34],[2.96,-1.26,.36],[2.54,-1.74,1.46],[1.7,-1.7,2.17]])
  const keyboard = group(model, .28, -1.74, 2.07)
  keyboard.rotation.x = .13
  box(keyboard, forest, 0, -.15, 0, 4.53, .32, 1.69, .15)
  box(keyboard, mint, 0, -.04, 0, 4.56, .28, 1.7, .14)
  box(keyboard, 0x204e53, 0, .099, 0, 4.31, .05, 1.41, .024)
  const keys = []
  for (let i=0; i<3; i++) {
    for (let j=0; j<10; j++) {
      if (i===2 && j>=3 && j<=7) continue
      const wide = i===2 && j===2
      const keycap = box(keyboard, j===9 ? [mint,0xffbb4c,0x51bdf2][i] : ivory,
        wide ? 0 : (j-4.5)*.422, .215, (i-1)*.452, wide?2.486:.383, .245, .42, .067)
      if (j===9) keys.push(keycap)
    }
  }
  function selectedGroup(event) { return event.detail }
  function select(index) {
    message(index)
    return progress => keys.forEach((part, i) => {
      part.position.y = .215 - (i===index ? .1*Math.sin(progress*pi) : 0)
    })
  }

  let rx = 0, ry = 0, drag = null, animation = 0, lost = false
  const reduced = matchMedia('(prefers-reduced-motion: reduce)')
  function draw() {
    if (lost) return
    model.rotation.set(pitch + rx, yaw + ry, roll, 'YXZ')
    renderer.render(scene, camera)
  }
  function layout() {
    const { width, height } = canvas.getBoundingClientRect()
    if (!width || !height) return
    const aspect = width / height
    const radius = Math.max(view, view * 1.2 / aspect)
    Object.assign(camera, { left:-radius*aspect, right:radius*aspect, top:radius-.19, bottom:-radius-.19 })
    camera.updateProjectionMatrix()
    renderer.setSize(width, height, false)
    draw()
  }

  // Animate only the transition between two states. No idle render loop.
  let finish
  function settle() {
    cancelAnimationFrame(animation)
    if (finish) finish(1)
    finish = null
    draw()
  }
  function animate(duration, update) {
    settle()
    finish = update
    if (reduced.matches || document.hidden || lost) return settle()
    const start = performance.now()
    const tick = now => {
      const f = Math.max(0, (now-start) / duration)
      if (f >= 1) return settle()
      update(1 - (1-f)**3)
      draw()
      animation = requestAnimationFrame(tick)
    }
    animation = requestAnimationFrame(tick)
  }
  let selected = -1
  document.addEventListener('select-group', event => {
    const choice = selectedGroup(event)
    if (choice === selected) return
    selected = choice
    settle()
    animate(430, select(choice))
  })
  canvas.onpointerdown = event => {
    settle()
    drag = [event.clientX, event.clientY, rx, ry]
    canvas.setPointerCapture(event.pointerId)
  }
  canvas.onpointermove = event => {
    if (!drag) return
    ry = drag[3] + (event.clientX-drag[0])*.012
    rx = T.MathUtils.clamp(drag[2] + (event.clientY-drag[1])*.012, -1, 1)
    draw()
  }
  canvas.onpointerup = canvas.onpointercancel = canvas.onlostpointercapture = () => { drag = null }
  const reset = () => { settle(); rx = ry = 0; draw() }
  holder.querySelector('.restore').onclick = reset
  canvas.onkeydown = event => {
    if (event.key === 'Home') {
      event.preventDefault()
      reset()
    } else if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
      event.preventDefault()
      settle()
      ry += event.key === 'ArrowLeft' ? -.3 : .3
      draw()
    }
  }
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault()
    lost = true
    settle()
    holder.classList.remove('live')
  })
  canvas.addEventListener('webglcontextrestored', () => {
    lost = false
    layout()
    holder.classList.add('live')
  })
  reduced.addEventListener('change', settle)
  document.addEventListener('visibilitychange', () => { if (document.hidden) settle() })
  new ResizeObserver(layout).observe(canvas)
  if (!reduced.matches) ry = -.48
  layout()
  holder.classList.add('live')
  animate(780, progress => { ry = -.48 * (1-progress) })
}
