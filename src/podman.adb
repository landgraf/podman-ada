--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Fixed;

package body Podman is

   Unix_Scheme : constant String := "unix://";

   Max_Path_Length : constant := 107;

   function Connect (URI : String; Timeout : Duration := Default_Timeout) return Connection is
      Path : constant String :=
        (if URI'Length > Unix_Scheme'Length
           and then URI (URI'First .. URI'First + Unix_Scheme'Length - 1) = Unix_Scheme
         then URI (URI'First + Unix_Scheme'Length .. URI'Last)
         else URI);
   begin
      if Path'Length = 0 or else Path (Path'First) /= '/' then
         raise Constraint_Error with "not the path of a unix socket: " & URI;
      elsif Path'Length > Max_Path_Length then
         raise Constraint_Error with "path of a unix socket too long: " & Path;
      end if;
      return (Path => To_Unbounded_String (Path), Timeout => Timeout);
   end Connect;

   function User_Socket (UID : Natural) return String is
     ("unix:///run/user/" & Ada.Strings.Fixed.Trim (UID'Image, Ada.Strings.Left)
      & "/podman/podman.sock");

   function Socket_Path (Conn : Connection) return String is (To_String (Conn.Path));

   function Timeout (Conn : Connection) return Duration is (Conn.Timeout);

   function With_Timeout (Conn : Connection; Timeout : Duration) return Connection is
     ((Path => Conn.Path, Timeout => Timeout));

   function Short_Id (Id : String) return String is
     (if Id'Length > 12 then Id (Id'First .. Id'First + 11) else Id);

end Podman;
