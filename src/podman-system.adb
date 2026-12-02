--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Podman.HTTP;
with Podman.JSON_Fields;

package body Podman.System is

   function Ping (Conn : Connection) return Boolean is
   begin
      return HTTP.Succeeded (HTTP.Request (Conn, HTTP.GET, "/_ping"));
   exception
      when others =>
         return False;
   end Ping;

   function Version (Conn : Connection) return String is
      Reply : constant HTTP.Response := HTTP.Request (Conn, HTTP.GET, "/version");
   begin
      HTTP.Check (Reply);
      return JSON_Fields.Text (JSON_Fields.Parse (To_String (Reply.Data)), "Version");
   end Version;

end Podman.System;
