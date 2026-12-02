--  AI-Generated: written with Claude Code (Claude Opus 5.5)

package Podman.System is

   function Ping (Conn : Connection) return Boolean;
   --  Whether podman answers on the socket; never raises

   function Version (Conn : Connection) return String;
   --  The version of podman, e.g. "5.8.3"

end Podman.System;
