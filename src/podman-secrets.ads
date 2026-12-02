--  AI-Generated: written with Claude Code (Claude Opus 5.5)

package Podman.Secrets is

   function Exists (Conn : Connection; Name : String) return Boolean;

   function Create
     (Conn    : Connection;
      Name    : String;
      Data    : String;
      Replace : Boolean := False) return String;
   --  Store Data as the secret Name with the file driver and return its ID. Without Replace,
   --  an existing secret of that name is a Conflict_Error.

   procedure Remove (Conn : Connection; Name : String);

end Podman.Secrets;
