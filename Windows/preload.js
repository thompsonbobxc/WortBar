// Bridge between the WortBar windows and the main process. Only these functions are available to the pages.
'use strict';
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('api', {
  httpGet: (url) => ipcRenderer.invoke('http:get', url),
  httpPost: (url, body, contentType) => ipcRenderer.invoke('http:post', url, body, contentType),
  storeGet: (key) => ipcRenderer.sendSync('store:get', key),
  storeSet: (key, value) => ipcRenderer.send('store:set', key, value),
  copy: (text) => ipcRenderer.send('clipboard:write', text),
  open: (url) => ipcRenderer.send('open:url', url),
  hide: () => ipcRenderer.send('panel:hide'),
  resize: (height) => ipcRenderer.send('panel:resize', height),
  setWidth: (width) => ipcRenderer.send('panel:width', width),
  showDaily: () => ipcRenderer.send('daily:show'),
  dailyResize: (height) => ipcRenderer.send('daily:resize', height),
  dailyClose: () => ipcRenderer.send('daily:close'),
  dailyLookup: (text) => ipcRenderer.send('daily:lookup', text),
  quit: () => ipcRenderer.send('app:quit'),
  info: () => ipcRenderer.sendSync('app:info'),
  setOpenAtLogin: (on) => ipcRenderer.send('app:setLogin', on),
  checkForUpdate: () => ipcRenderer.send('update:check'),
  installUpdate: () => ipcRenderer.send('update:install'),
  updateState: () => ipcRenderer.sendSync('update:get'),
  snapshotReady: () => ipcRenderer.send('snapshot:ready'),
  on: (channel, fn) => {
    const allowed = ['panel:shown', 'panel:lookup', 'panel:open', 'update:state', 'snapshot:run'];
    if (allowed.includes(channel)) ipcRenderer.on(channel, (_e, ...args) => fn(...args));
  },
});
