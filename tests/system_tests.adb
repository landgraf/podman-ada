--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Unbounded;

with AUnit.Assertions;

with Fake_Podman;
with Podman.System;

package body System_Tests is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use AUnit.Test_Cases.Registration;
   use Podman;

   procedure Test_Ping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "OK", "text/plain");
      Assert (System.Ping (Fake_Podman.Conn), "ping");
      Assert (To_String (Fake_Podman.Last_Request.Path), "/v5.0.0/libpod/_ping", "path");
      Fake_Podman.Queue_Reply (500, "");
      Assert (not System.Ping (Fake_Podman.Conn), "failed ping");
   end Test_Ping;

   procedure Test_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply
        (200, "{""Platform"":{""Name"":""linux/amd64""},""Components"":[],""Version"":""5.8.3"","
         & """ApiVersion"":""1.41"",""MinAPIVersion"":""1.24"",""Os"":""linux""}");
      Assert (System.Version (Fake_Podman.Conn), "5.8.3", "version");
      Assert (To_String (Fake_Podman.Last_Request.Path), "/v5.0.0/libpod/version", "path");
   end Test_Version;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Ping'Access, "Ping");
      Register_Routine (T, Test_Version'Access, "Version");
   end Register_Tests;

   overriding function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("System");
   end Name;

   overriding procedure Set_Up (T : in out Test) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Reset;
   end Set_Up;

end System_Tests;
