import Main from './src/Main.elm'
import { start } from './app.js'
import './css/style.css'

start({ Main, flags: { device: 'WEB_BROWSER' } })