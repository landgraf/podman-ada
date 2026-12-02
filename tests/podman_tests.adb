--  AI-Generated: written with Claude Code (Claude Opus 5.5)

--  Usage: podman-tests [SOCKET]
--  SOCKET is where the fake podman listens, test.sock in the current directory by default

with Ada.Command_Line;
with Ada.Directories;

with AUnit;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

with Containers_Tests;
with Fake_Podman;
with HTTP_Tests;
with Images_Tests;
with Secrets_Tests;
with System_Tests;

procedure Podman_Tests is

   use type AUnit.Status;

   type Test_Access is access all AUnit.Test_Cases.Test_Case'Class;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Test_Access'(new HTTP_Tests.Test));
      Result.Add_Test (Test_Access'(new System_Tests.Test));
      Result.Add_Test (Test_Access'(new Containers_Tests.Test));
      Result.Add_Test (Test_Access'(new Images_Tests.Test));
      Result.Add_Test (Test_Access'(new Secrets_Tests.Test));
      return Result;
   end Suite;

   function Run is new AUnit.Run.Test_Runner_With_Status (Suite);

   Reporter : AUnit.Reporter.Text.Text_Reporter;
   Result   : AUnit.Status;
begin
   Fake_Podman.Start
     (if Ada.Command_Line.Argument_Count > 0
      then Ada.Command_Line.Argument (1)
      else Ada.Directories.Current_Directory & "/test.sock");
   Result := Run (Reporter);
   Fake_Podman.Stop;
   Ada.Command_Line.Set_Exit_Status
     (if Result = AUnit.Success then Ada.Command_Line.Success else Ada.Command_Line.Failure);
end Podman_Tests;
