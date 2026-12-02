--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Unbounded;

with AUnit.Assertions;

with Fake_Podman;
with Podman.Secrets;

package body Secrets_Tests is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use AUnit.Test_Cases.Registration;
   use Podman;

   function Last_Path return String is (To_String (Fake_Podman.Last_Request.Path));

   procedure Test_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (204);
      Assert (Secrets.Exists (Fake_Podman.Conn, "device"), "exists");
      Assert (Last_Path, "/v5.0.0/libpod/secrets/device/exists", "path");
      Fake_Podman.Queue_Reply (404, "{""message"":""no such secret""}");
      Assert (not Secrets.Exists (Fake_Podman.Conn, "device"), "doesn't exist");
      Fake_Podman.Queue_Reply (500, "{""message"":""broken""}");
      Assert (Secrets.Exists (Fake_Podman.Conn, "device"), "error raised");
   exception
      when API_Error => null;
   end Test_Exists;

   procedure Test_Create (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "{""ID"":""c0ffee""}");
      Assert (Secrets.Create (Fake_Podman.Conn, "device", "KEY=value" & ASCII.LF), "c0ffee", "ID");
      declare
         Sent : constant Fake_Podman.Request := Fake_Podman.Last_Request;
      begin
         Assert (To_String (Sent.Path), "/v5.0.0/libpod/secrets/create?name=device", "path");
         Assert (To_String (Sent.Content), "KEY=value" & ASCII.LF, "data");
         Assert (Fake_Podman.Header (Sent, "content-type"), "application/octet-stream", "type");
      end;

      Fake_Podman.Queue_Reply (200, "{""ID"":""c0ffee""}");
      Assert (Secrets.Create (Fake_Podman.Conn, "device", "x", Replace => True), "c0ffee", "ID");
      Assert (Last_Path, "/v5.0.0/libpod/secrets/create?name=device&replace=true", "replace");

      Fake_Podman.Queue_Reply (409, "{""message"":""device: secret name in use""}");
      Assert (Secrets.Create (Fake_Podman.Conn, "device", "x") = "", "duplicate didn't raise");
   exception
      when Conflict_Error => null;
   end Test_Create;

   procedure Test_Remove (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (204);
      Secrets.Remove (Fake_Podman.Conn, "device");
      Assert (To_String (Fake_Podman.Last_Request.Method), "DELETE", "method");
      Assert (Last_Path, "/v5.0.0/libpod/secrets/device", "path");
      Fake_Podman.Queue_Reply (404, "{""message"":""no such secret""}");
      Secrets.Remove (Fake_Podman.Conn, "device");
      Assert (False, "removing a missing secret didn't raise");
   exception
      when Not_Found_Error => null;
   end Test_Remove;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Exists'Access, "Exists");
      Register_Routine (T, Test_Create'Access, "Create");
      Register_Routine (T, Test_Remove'Access, "Remove");
   end Register_Tests;

   overriding function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Secrets");
   end Name;

   overriding procedure Set_Up (T : in out Test) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Reset;
   end Set_Up;

end Secrets_Tests;
