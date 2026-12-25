// A random id for this browser. Kept outside the app state so backups and sign-ins never carry it.
const KEY = 'azz.device'
const make = () => `dev_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`
let id
try {
  id = localStorage.getItem(KEY)
  if (!id) { id = make(); localStorage.setItem(KEY, id) }
} catch { id = make() }

export const DEVICE_ID = id
/** An invoice can be changed or downloaded only on the device that created it. */
export const isMine = (inv) => !inv.deviceId || inv.deviceId === DEVICE_ID
