--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with GNATCOLL.JSON;

with Podman.HTTP;
with Podman.JSON_Fields;

package body Podman.Secrets is

   function Exists (Conn : Connection; Name : String) return Boolean is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.GET, "/secrets/" & HTTP.Encode (Name) & "/exists");
   begin
      if Reply.Status = 404 then
         return False;
      end if;
      HTTP.Check (Reply);
      return True;
   end Exists;

   function Create
     (Conn    : Connection;
      Name    : String;
      Data    : String;
      Replace : Boolean := False) return String
   is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.POST,
                      "/secrets/create?" & HTTP.Parameter ("name", Name)
                      & (if Replace then "&" & HTTP.Parameter ("replace", True) else ""),
                      Content      => Data,
                      Content_Type => "application/octet-stream");
   begin
      HTTP.Check (Reply);
      declare
         Report : constant GNATCOLL.JSON.JSON_Value := JSON_Fields.Parse (To_String (Reply.Data));
         Id     : constant String := JSON_Fields.Text (Report, "ID");
      begin
         return (if Id'Length > 0 then Id else JSON_Fields.Text (Report, "Id"));
      end;
   end Create;

   procedure Remove (Conn : Connection; Name : String) is
   begin
      HTTP.Check (HTTP.Request (Conn, HTTP.DELETE, "/secrets/" & HTTP.Encode (Name)));
   end Remove;

end Podman.Secrets;
