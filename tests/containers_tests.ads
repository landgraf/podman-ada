--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with AUnit;
with AUnit.Test_Cases;

package Containers_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test);
   overriding function Name (T : Test) return AUnit.Message_String;
   overriding procedure Set_Up (T : in out Test);

end Containers_Tests;
