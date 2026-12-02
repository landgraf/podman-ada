--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Unbounded;

with AUnit.Assertions;
with GNATCOLL.JSON;

with Fake_Podman;
with Podman.Containers;
with Podman.JSON_Fields;

package body Containers_Tests is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use AUnit.Test_Cases.Registration;
   use GNATCOLL.JSON;
   use Podman;
   use Podman.Containers;

   Image_URI : constant String :=
     "101399050792.dkr.ecr.eu-central-1.amazonaws.com/viso-camera-feeder:latest";

   List_Reply : constant String :=
     "[{""AutoRemove"":false,""Command"":[""python3""],"
     & """Created"":""2026-12-02T08:00:00.123456789Z"",""Exited"":false,"
     & """ExitedAt"":-62135596800,""ExitCode"":0,"
     & """Id"":""3f1c2a9d8e7b6c5d4e3f2a1b0c9d8e7f6a5b4c3d2e1f0a9b8c7d6e5f4a3b2c1d"","
     & """Image"":""" & Image_URI & """,""ImageID"":""a1b2c3"",""IsInfra"":false,"
     & """Labels"":null,""Mounts"":[""/viso""],""Names"":[""node-1""],""Namespaces"":{},"
     & """Networks"":[],""Pid"":1234,""Pod"":"""",""PodName"":"""",""Ports"":null,"
     & """Restarts"":0,""Size"":null,""StartedAt"":1764662401,""State"":""running"","
     & """Status"":""""},"
     & "{""Id"":""ffff"",""Image"":""localhost/podman-pause:5.8.3"",""Names"":[""pause""],"
     & """State"":""exited""}]";

   Inspect_Reply : constant String :=
     "{""Id"":""3f1c2a9d8e7b6c5d4e3f2a1b0c9d8e7f6a5b4c3d2e1f0a9b8c7d6e5f4a3b2c1d"","
     & """Created"":""2026-12-02T08:00:00.123456789Z"",""Path"":""python3"",""Args"":[],"
     & """State"":{""OciVersion"":""1.2.0"",""Status"":""running"",""Running"":true,"
     & """Paused"":false,""Pid"":1234,""ExitCode"":0,"
     & """StartedAt"":""2026-12-02T08:00:01.5Z"",""FinishedAt"":""0001-01-01T00:00:00Z"","
     & """Health"":{""Status"":"""",""FailingStreak"":0,""Log"":null}},"
     & """Image"":""a1b2c3"",""ImageName"":""" & Image_URI & """,""Name"":""node-1"","
     & """RestartCount"":0,""Config"":{""Hostname"":""h"","
     & """Env"":[""PATH=/usr/bin"",""NODE_ID=node-1"",""WEIGHT=1.5"","
     & """NODE_TYPE=camera-feed"",""EMPTY=""],""Cmd"":null,"
     & """Image"":""" & Image_URI & """,""Tty"":false,"
     & """Annotations"":{""run.oci.keep_original_groups"":""1""}},"
     & """HostConfig"":{""CpuShares"":1536}}";

   Stats_Reply : constant String :=
     "{""Error"":null,""Stats"":[{""AvgCPU"":3.2,""ContainerID"":""3f1c"",""Name"":""node-1"","
     & """PerCPU"":null,""CPU"":12.6,""CPUNano"":1,""MemUsage"":104857600,"
     & """MemLimit"":8222789632,""MemPerc"":1.27,""PIDs"":12}]}";

   function Last_Path return String is (To_String (Fake_Podman.Last_Request.Path));
   function Last_Method return String is (To_String (Fake_Podman.Last_Request.Method));

   procedure Test_List (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, List_Reply);
      declare
         Items : constant Summary_Vectors.Vector := List (Fake_Podman.Conn, All_Containers => True);
      begin
         Assert (Last_Path, "/v5.0.0/libpod/containers/json?all=true", "path");
         Assert (Natural (Items.Length) = 2, "two containers");
         Assert (Short_Id (To_String (Items (1).Id)), "3f1c2a9d8e7b", "ID");
         Assert (Items (1).Names (1), "node-1", "name");
         Assert (To_String (Items (1).Image), Image_URI, "image");
         Assert (To_String (Items (1).State), "running", "state");
         Assert (To_String (Items (2).State), "exited", "state of the second");
      end;

      Fake_Podman.Queue_Reply (200, "[]");
      Assert (List (Fake_Podman.Conn).Is_Empty, "no containers");
      Assert (Last_Path, "/v5.0.0/libpod/containers/json?all=false", "running only");
   end Test_List;

   procedure Test_Inspect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, Inspect_Reply);
      declare
         Item : constant Info := Inspect (Fake_Podman.Conn, "node-1");
      begin
         Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/json", "path");
         Assert (To_String (Item.Name), "node-1", "name");
         Assert (To_String (Item.Image), Image_URI, "image");
         Assert (To_String (Item.Image_Id), "a1b2c3", "image ID");
         Assert (To_String (Item.Status), "running", "status");
         Assert (Item.Running, "running");
         Assert (not Item.Tty, "TTY");
         Assert (To_String (Item.Started_At), "2026-12-02T08:00:01.5Z", "started at");
         Assert (Natural (Item.Env.Length) = 5, "environment");
         Assert (Env_Value (Item, "NODE_ID"), "node-1", "NODE_ID");
         Assert (Env_Value (Item, "WEIGHT"), "1.5", "WEIGHT");
         Assert (Env_Value (Item, "NODE"), "", "prefix of a name");
         Assert (Has_Env (Item, "EMPTY"), "empty variable is set");
         Assert (Env_Value (Item, "EMPTY"), "", "empty variable");
         Assert (not Has_Env (Item, "MISSING"), "missing variable");
         Assert (JSON_Fields.Number (JSON_Fields.Field (Item.Raw, "HostConfig"), "CpuShares")
                   = 1536, "raw reply");
      end;

      Fake_Podman.Queue_Reply (404, "{""cause"":""no such container"",""message"":""nope""}");
      declare
         Item : constant Info := Inspect (Fake_Podman.Conn, "gone");
      begin
         Assert (False, "found " & To_String (Item.Name));
      end;
   exception
      when Not_Found_Error => null;
   end Test_Inspect;

   procedure Test_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (204);
      Assert (Exists (Fake_Podman.Conn, "node-1"), "exists");
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/exists", "path");
      Fake_Podman.Queue_Reply (404, "{""message"":""no such container""}");
      Assert (not Exists (Fake_Podman.Conn, "node-2"), "doesn't exist");
   end Test_Exists;

   procedure Test_Life_Cycle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (204);
      Start (Fake_Podman.Conn, "node-1");
      Assert (Last_Method, "POST", "start method");
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/start", "start");

      Fake_Podman.Queue_Reply (304);
      Start (Fake_Podman.Conn, "node-1");

      Fake_Podman.Queue_Reply (204);
      Restart (Fake_Podman.Conn, "node-1");
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/restart", "restart");

      Fake_Podman.Queue_Reply (204);
      Restart (Fake_Podman.Conn, "node-1", Timeout => 5);
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/restart?t=5", "restart with timeout");

      Fake_Podman.Queue_Reply (204);
      Stop (Fake_Podman.Conn, "node-1", Timeout => 0);
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/stop?t=0", "stop");

      Fake_Podman.Queue_Reply (204);
      Kill (Fake_Podman.Conn, "node-1");
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/kill?signal=SIGKILL", "kill");

      Fake_Podman.Queue_Reply (200, "[{""Id"":""3f1c"",""Err"":null}]");
      Remove (Fake_Podman.Conn, "node-1", Force => True);
      Assert (Last_Method, "DELETE", "remove method");
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1?force=true", "remove");

      Fake_Podman.Queue_Reply (409, "{""message"":""container is not running""}");
      Kill (Fake_Podman.Conn, "node-1");
      Assert (False, "killing a stopped container didn't raise");
   exception
      when Conflict_Error => null;
   end Test_Life_Cycle;

   function Flow_Spec return Spec is
      Item : Spec;
   begin
      Item.Image := To_Unbounded_String (Image_URI);
      Item.Name := To_Unbounded_String ("node-1");
      Item.Env.Insert ("NODE_ID", "node-1");
      Item.Env.Insert ("WEIGHT", "1.5");
      Item.Annotations.Insert ("run.oci.keep_original_groups", "1");
      Item.Cap_Add.Append ("SYS_RAWIO");
      Item.Devices.Append ("nvidia.com/gpu=all");
      Item.Mounts.Append
        (Mount'(To_Unbounded_String ("/viso"), To_Unbounded_String ("/viso"), False));
      Item.Mounts.Append
        (Mount'(To_Unbounded_String ("/sys"), To_Unbounded_String ("/sys"), True));
      Item.Host_Network := True;
      Item.Host_IPC := True;
      Item.Privileged := True;
      Item.CPU_Shares := 1536;
      Item.Set_Pids_Limit := True;
      Item.Pids_Limit := -1;
      Item.Restart_Policy := To_Unbounded_String ("unless-stopped");
      return Item;
   end Flow_Spec;

   procedure Test_Spec (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use JSON_Fields;
      Value  : constant JSON_Value := Parse (To_JSON (Flow_Spec));
      Mounts : constant JSON_Array := Get (Field (Value, "mounts"));
      Limits : constant JSON_Value := Field (Value, "resource_limits");
   begin
      Assert (Text (Value, "image"), Image_URI, "image");
      Assert (Text (Value, "name"), "node-1", "name");
      Assert (Text (Field (Value, "env"), "WEIGHT"), "1.5", "env");
      Assert (Text (Field (Value, "annotations"), "run.oci.keep_original_groups"), "1",
              "annotations");
      Assert (Texts (Value, "cap_add").First_Element, "SYS_RAWIO", "capabilities");
      Assert (Text (Get (JSON_Array'(Get (Field (Value, "devices"))), 1), "path"),
              "nvidia.com/gpu=all", "CDI device");
      Assert (Length (Mounts) = 2, "mounts");
      Assert (Text (Get (Mounts, 1), "type"), "bind", "mount type");
      Assert (Text (Get (Mounts, 1), "source"), "/viso", "mount source");
      Assert (Text (Get (Mounts, 1), "destination"), "/viso", "mount destination");
      Assert (Texts (Get (Mounts, 1), "options").Contains ("rw"), "read-write mount");
      Assert (Texts (Get (Mounts, 2), "options").Contains ("ro"), "read-only mount");
      Assert (Text (Field (Value, "netns"), "nsmode"), "host", "host network");
      Assert (Text (Field (Value, "ipcns"), "nsmode"), "host", "host IPC");
      Assert (Flag (Value, "privileged"), "privileged");
      Assert (Number (Field (Limits, "cpu"), "shares") = 1536, "CPU shares");
      Assert (Number (Field (Limits, "pids"), "limit") = -1, "pids limit");
      Assert (Text (Value, "restart_policy"), "unless-stopped", "restart policy");
   end Test_Spec;

   procedure Test_Minimal_Spec (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Item : Spec;
   begin
      Item.Image := To_Unbounded_String ("alpine");
      Assert (To_JSON (Item), "{""image"":""alpine""}", "only the image");
   end Test_Minimal_Spec;

   procedure Test_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (201, "{""Id"":""3f1c2a9d8e7b6c5d"",""Warnings"":[]}");
      Fake_Podman.Queue_Reply (204);
      Assert (Run (Fake_Podman.Conn, Flow_Spec), "3f1c2a9d8e7b6c5d", "ID");
      Assert (Fake_Podman.Request_Count = 2, "create and start");
      declare
         Create_Request : constant Fake_Podman.Request := Fake_Podman.Get_Request (1);
      begin
         Assert (To_String (Create_Request.Path), "/v5.0.0/libpod/containers/create", "create");
         Assert (To_String (Create_Request.Content), To_JSON (Flow_Spec), "spec sent");
      end;
      Assert (Last_Path, "/v5.0.0/libpod/containers/3f1c2a9d8e7b6c5d/start", "start by ID");

      Fake_Podman.Reset;
      Fake_Podman.Queue_Reply
        (500, "{""message"":""image not known""}");
      declare
         Id : constant String := Run (Fake_Podman.Conn, Flow_Spec);
      begin
         Assert (False, "created " & Id);
      end;
   exception
      when API_Error =>
         Assert (Fake_Podman.Request_Count = 1, "no start after a failed create");
   end Test_Run;

   procedure Test_Demultiplex (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      function Frame (Stream : Character; Payload : String) return String is
        (Stream & ASCII.NUL & ASCII.NUL & ASCII.NUL
         & Character'Val (Payload'Length / 16#1000000#)
         & Character'Val (Payload'Length / 16#10000# mod 256)
         & Character'Val (Payload'Length / 256 mod 256)
         & Character'Val (Payload'Length mod 256) & Payload);

      Long : constant String (1 .. 300) := [others => 'y'];
   begin
      Assert (Demultiplex (Frame (Character'Val (1), "out" & ASCII.LF)
                           & Frame (Character'Val (2), "err" & ASCII.LF)
                           & Frame (Character'Val (1), Long)),
              "out" & ASCII.LF & "err" & ASCII.LF & Long, "frames");
      Assert (Demultiplex (""), "", "empty");
      Assert (Demultiplex (Frame (Character'Val (1), "ok") & ASCII.NUL & ASCII.NUL), "ok",
              "incomplete header");
   end Test_Demultiplex;

   procedure Test_Logs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Framed : constant String :=
        Character'Val (1) & ASCII.NUL & ASCII.NUL & ASCII.NUL & ASCII.NUL & ASCII.NUL
        & ASCII.NUL & Character'Val (6) & "hello" & ASCII.LF;
   begin
      Fake_Podman.Queue_Reply (200, Inspect_Reply);
      Fake_Podman.Queue_Reply (200, Framed, "application/octet-stream");
      Assert (Logs (Fake_Podman.Conn, "node-1", Tail => 100), "hello" & ASCII.LF, "logs");
      Assert (Last_Path, "/v5.0.0/libpod/containers/node-1/logs?stdout=true&stderr=true&tail=100",
              "path");

      Fake_Podman.Queue_Reply
        (200, "{""Id"":""x"",""Config"":{""Tty"":true},""State"":{}}");
      Fake_Podman.Queue_Reply (200, "raw output", "application/octet-stream");
      Assert (Logs (Fake_Podman.Conn, "x"), "raw output", "logs of a container with a TTY");
      Assert (Last_Path, "/v5.0.0/libpod/containers/x/logs?stdout=true&stderr=true", "all lines");
   end Test_Logs;

   procedure Test_Stats (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, Stats_Reply);
      declare
         Usage : constant Stats := Get_Stats (Fake_Podman.Conn, "node-1");
      begin
         Assert (Last_Path, "/v5.0.0/libpod/containers/stats?containers=node-1&stream=false",
                 "path");
         Assert (abs (Usage.CPU - 12.6) < 0.001, "CPU");
         Assert (abs (Usage.Mem_Perc - 1.27) < 0.001, "memory percent");
         Assert (Usage.Mem_Usage = 104_857_600, "memory usage");
         Assert (Usage.Mem_Limit = 8_222_789_632, "memory limit");
      end;

      declare
         Whole : constant Stats := Parse_Stats ("{""Stats"":[{""CPU"":3,""MemPerc"":0}]}");
      begin
         Assert (Whole.CPU = 3.0, "integer CPU");
      end;

      begin
         declare
            Usage : constant Stats := Parse_Stats ("{""Error"":null,""Stats"":[]}");
         begin
            Assert (False, "stats without sample:" & Usage.CPU'Image);
         end;
      exception
         when API_Error => null;
      end;

      Fake_Podman.Queue_Reply (404, "{""message"":""container is stopped""}");
      declare
         Usage : constant Stats := Get_Stats (Fake_Podman.Conn, "node-1");
      begin
         Assert (False, "stats of a stopped container:" & Usage.CPU'Image);
      end;
   exception
      when Not_Found_Error => null;
   end Test_Stats;

   procedure Test_Invalid_Reply (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (200, "{""not"":""a list""}");
      declare
         Items : constant Summary_Vectors.Vector := List (Fake_Podman.Conn);
      begin
         Assert (False, "listed" & Items.Length'Image);
      end;
   exception
      when API_Error => null;
   end Test_Invalid_Reply;

   procedure Test_Name_Encoding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue_Reply (204);
      Start (Fake_Podman.Conn, "a b/c");
      Assert (Last_Path, "/v5.0.0/libpod/containers/a%20b%2Fc/start", "encoded name");
   end Test_Name_Encoding;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_List'Access, "List");
      Register_Routine (T, Test_Inspect'Access, "Inspect and environment");
      Register_Routine (T, Test_Exists'Access, "Exists");
      Register_Routine (T, Test_Life_Cycle'Access, "Start, stop, restart, kill, remove");
      Register_Routine (T, Test_Spec'Access, "Spec of a flow container");
      Register_Routine (T, Test_Minimal_Spec'Access, "Minimal spec");
      Register_Routine (T, Test_Run'Access, "Run");
      Register_Routine (T, Test_Demultiplex'Access, "Demultiplexing");
      Register_Routine (T, Test_Logs'Access, "Logs");
      Register_Routine (T, Test_Stats'Access, "Stats");
      Register_Routine (T, Test_Invalid_Reply'Access, "Invalid reply");
      Register_Routine (T, Test_Name_Encoding'Access, "Name encoding");
   end Register_Tests;

   overriding function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Containers");
   end Name;

   overriding procedure Set_Up (T : in out Test) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Reset;
   end Set_Up;

end Containers_Tests;
