-- Internal application registry. This directory is managed by Crystal OS.
-- It is intentionally excluded from the client file manager.
return {
 version="0.3.0",
 apps={
  {id="files",name="My files",entry="builtin"},
  {id="settings",name="Settings",entry="builtin"},
  {id="info",name="System info",entry="builtin"}
 }
}
