--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Exceptions;
with Ada.Strings.Unbounded;

with AUnit.Assertions;

with Fake_Podman;
with Podman.Images;

package body Images_Tests is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use AUnit.Test_Cases.Registration;
   use Podman;
   use Podman.Images;

   function Last_Path return String is (To_String (Fake_Podman.Last_Request.Path));

   function Creds (User, Password : String) return Credentials is
     ((To_Unbounded_String (User), To_Unbounded_String (Password)));

   procedure Test_List (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply
        (200,
         "[{""Id"":""a1b2c3"",""ParentId"":"""",""RepoTags"":[""docker.io/library/alpine:3""],"
         & """RepoDigests"":[],""Created"":1764662400,""Size"":8123456,""SharedSize"":0,"
         & """VirtualSize"":8123456,""Labels"":null,""Containers"":1,""Names"":[],"
         & """Digest"":""sha256:x"",""History"":[]},"
         & "{""Id"":""d4e5f6"",""RepoTags"":null,""Created"":1,""Size"":2}]");
      declare
         Items : constant Summary_Vectors.Vector := List (Fake_Podman.Conn);
      begin
         Assert (Last_Path, "/v5.0.0/libpod/images/json?all=false", "path");
         Assert (Natural (Items.Length) = 2, "two images");
         Assert (To_String (Items (1).Id), "a1b2c3", "ID");
         Assert (Items (1).Repo_Tags.First_Element, "docker.io/library/alpine:3", "tag");
         Assert (Items (1).Created = 1_764_662_400, "created");
         Assert (Items (1).Size = 8_123_456, "size");
         Assert (Items (2).Repo_Tags.Is_Empty, "dangling image");
      end;
   end Test_List;

   procedure Test_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (204);
      Assert (Exists (Fake_Podman.Conn, "localhost/visodevice:latest"), "exists");
      Assert (Last_Path, "/v5.0.0/libpod/images/localhost%2Fvisodevice%3Alatest/exists", "path");
      Fake_Podman.Queue_Reply (404, "{""message"":""no such image""}");
      Assert (not Exists (Fake_Podman.Conn, "nothing"), "doesn't exist");
   end Test_Exists;

   procedure Test_Auth_Header (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Auth_Header (Creds ("AWS", "secret")),
              "eyJwYXNzd29yZCI6InNlY3JldCIsInVzZXJuYW1lIjoiQVdTIn0=", "padded");
      Assert (Auth_Header (Creds ("u", "a?>~~")),
              "eyJwYXNzd29yZCI6ImE_Pn5-IiwidXNlcm5hbWUiOiJ1In0=", "URL alphabet");
   end Test_Auth_Header;

   procedure Test_Pull (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Lines  : String_Vectors.Vector;
      Chunks : String_Vectors.Vector;

      procedure Progress (Line : String) is
      begin
         Lines.Append (Line);
      end Progress;
   begin
      Chunks.Append ("{""stream"":""Trying to pull docker.io/library/alpine:3...\n""}" & ASCII.LF
                     & "{""stream"":""Getting image source");
      Chunks.Append (" signatures\n""}" & ASCII.LF);
      Chunks.Append ("{""images"":[""a1b2c3""],""id"":""a1b2c3""}" & ASCII.LF);
      Fake_Podman.Queue_Chunked (200, Chunks);

      Assert (Pull (Fake_Podman.Conn, "docker.io/library/alpine:3", Creds ("AWS", "secret"),
                    Progress => Progress'Access),
              "a1b2c3", "image ID");
      declare
         Sent : constant Fake_Podman.Request := Fake_Podman.Last_Request;
      begin
         Assert (To_String (Sent.Method), "POST", "method");
         Assert (To_String (Sent.Path),
                 "/v5.0.0/libpod/images/pull?reference=docker.io%2Flibrary%2Falpine%3A3"
                 & "&policy=always", "path");
         Assert (Fake_Podman.Header (Sent, "x-registry-auth"),
                 "eyJwYXNzd29yZCI6InNlY3JldCIsInVzZXJuYW1lIjoiQVdTIn0=", "credentials");
      end;
      Assert (Natural (Lines.Length) = 2, "progress lines");
      Assert (Lines (1), "Trying to pull docker.io/library/alpine:3...", "first line");
      Assert (Lines (2), "Getting image source signatures", "line split between chunks");
   end Test_Pull;

   procedure Test_Pull_Anonymous (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "{""images"":[""ffee""],""id"":""ffee""}");
      Assert (Pull (Fake_Podman.Conn, "192.168.11.5:5000/feeder:1", TLS_Verify => False), "ffee",
              "ID without a final newline");
      Assert (Fake_Podman.Header (Fake_Podman.Last_Request, "x-registry-auth"), "",
              "no credentials");
      Assert (Last_Path, "/v5.0.0/libpod/images/pull?reference=192.168.11.5%3A5000%2Ffeeder%3A1"
              & "&policy=always&tlsVerify=false", "insecure registry");
   end Test_Pull_Anonymous;

   procedure Test_Pull_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply
        (200, "{""stream"":""Trying to pull x...\n""}" & ASCII.LF
         & "{""error"":""initializing source docker://x: unauthorized""}" & ASCII.LF);
      declare
         Id : constant String := Pull (Fake_Podman.Conn, "x");
      begin
         Assert (False, "pulled " & Id);
      end;
   exception
      when E : API_Error =>
         Assert (Ada.Exceptions.Exception_Message (E),
                 "initializing source docker://x: unauthorized", "message of podman");
   end Test_Pull_Failure;

   procedure Test_Pull_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (400, "{""message"":""reference must be a registry reference""}");
      declare
         Id : constant String := Pull (Fake_Podman.Conn, "oci:/x");
      begin
         Assert (False, "pulled " & Id);
      end;
   exception
      when E : API_Error =>
         Assert (Ada.Exceptions.Exception_Message (E), "reference must be a registry reference",
                 "message");
   end Test_Pull_Rejected;

   procedure Test_Pull_Without_Id (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "{""stream"":""x\n""}" & ASCII.LF);
      declare
         Id : constant String := Pull (Fake_Podman.Conn, "x");
      begin
         Assert (False, "pulled " & Id);
      end;
   exception
      when API_Error => null;
   end Test_Pull_Without_Id;

   procedure Test_Remove (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "{""Deleted"":[""a1b2c3""],""Untagged"":[],""ExitCode"":0}");
      Remove (Fake_Podman.Conn, "a1b2c3", Force => True);
      Assert (To_String (Fake_Podman.Last_Request.Method), "DELETE", "method");
      Assert (Last_Path, "/v5.0.0/libpod/images/a1b2c3?force=true", "path");

      Fake_Podman.Queue_Reply (409, "{""message"":""image used by 3f1c: image is in use""}");
      Remove (Fake_Podman.Conn, "a1b2c3");
      Assert (False, "removing an image in use didn't raise");
   exception
      when Conflict_Error => null;
   end Test_Remove;

   procedure Test_Import (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "{""Id"":""sha256:99""}");
      Assert (Import (Fake_Podman.Conn, "localhost/visodevice:latest", "/data/visodevice.tar"),
              "sha256:99", "ID");
      Assert (Last_Path, "/v5.0.0/libpod/images/import?reference=localhost%2Fvisodevice%3Alatest"
              & "&URL=%2Fdata%2Fvisodevice.tar", "path");
   end Test_Import;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_List'Access, "List");
      Register_Routine (T, Test_Exists'Access, "Exists");
      Register_Routine (T, Test_Auth_Header'Access, "Registry credentials");
      Register_Routine (T, Test_Pull'Access, "Pull with progress");
      Register_Routine (T, Test_Pull_Anonymous'Access, "Pull without credentials");
      Register_Routine (T, Test_Pull_Failure'Access, "Failed pull");
      Register_Routine (T, Test_Pull_Rejected'Access, "Rejected pull");
      Register_Routine (T, Test_Pull_Without_Id'Access, "Pull without result");
      Register_Routine (T, Test_Remove'Access, "Remove");
      Register_Routine (T, Test_Import'Access, "Import");
   end Register_Tests;

   overriding function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Images");
   end Name;

   overriding procedure Set_Up (T : in out Test) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Reset;
   end Set_Up;

end Images_Tests;
