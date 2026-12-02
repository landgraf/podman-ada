--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with GNATCOLL.JSON;

package Podman.Containers is

   use Ada.Strings.Unbounded;

   --  Listing and inspecting

   type Summary is record
      Id      : Unbounded_String;
      Names   : String_Vectors.Vector;
      Image   : Unbounded_String;
      --  The image as the container was created from it, e.g. "docker.io/library/alpine:3"
      Image_Id : Unbounded_String;
      State   : Unbounded_String;
      --  "created", "running", "exited", ...
      Created : Unbounded_String;
   end record;

   package Summary_Vectors is new Ada.Containers.Vectors (Positive, Summary);

   function List
     (Conn : Connection; All_Containers : Boolean := False) return Summary_Vectors.Vector;
   --  The running containers, or all of them

   function Parse_List (Text : String) return Summary_Vectors.Vector;

   type Info is record
      Id         : Unbounded_String;
      Name       : Unbounded_String;
      Image      : Unbounded_String;
      --  Config.Image: the name the container was created with
      Image_Id   : Unbounded_String;
      Status     : Unbounded_String;
      --  State.Status: "created", "running", "exited", ...
      Running    : Boolean := False;
      Started_At : Unbounded_String;
      Created    : Unbounded_String;
      Tty        : Boolean := False;
      Env        : String_Vectors.Vector;
      --  "NAME=value" items
      Raw        : GNATCOLL.JSON.JSON_Value;
      --  The whole reply, for what isn't above
   end record;

   function Inspect (Conn : Connection; Name : String) return Info;
   --  Name is a name or an ID, also in the operations below

   function Parse_Info (Text : String) return Info;

   function Exists (Conn : Connection; Name : String) return Boolean;

   function Env_Value (Item : Info; Key : String) return String;
   --  The value of the environment variable Key, or "" if it's not set

   function Has_Env (Item : Info; Key : String) return Boolean;

   --  Life cycle

   Default_Stop_Timeout : constant Integer := -1;
   --  Wait as long as the container's own stop timeout before killing it

   procedure Start (Conn : Connection; Name : String);
   --  Starting a running container does nothing

   procedure Stop (Conn : Connection; Name : String; Timeout : Integer := Default_Stop_Timeout);

   procedure Restart (Conn : Connection; Name : String; Timeout : Integer := Default_Stop_Timeout);

   procedure Kill (Conn : Connection; Name : String; Signal : String := "SIGKILL");
   --  Conflict_Error if the container isn't running

   procedure Remove (Conn : Connection; Name : String; Force : Boolean := False);
   --  With Force, a running container is killed first

   --  Creating

   type Mount is record
      Source      : Unbounded_String;
      Destination : Unbounded_String;
      Read_Only   : Boolean := False;
   end record;
   --  A bind mount of a host path

   package Mount_Vectors is new Ada.Containers.Vectors (Positive, Mount);

   type Spec is record
      Image          : Unbounded_String;
      Name           : Unbounded_String;
      Env            : String_Maps.Map;
      Annotations    : String_Maps.Map;
      Cap_Add        : String_Vectors.Vector;
      Devices        : String_Vectors.Vector;
      --  Device paths or CDI names such as "nvidia.com/gpu=all"
      Mounts         : Mount_Vectors.Vector;
      Host_Network   : Boolean := False;
      Host_IPC       : Boolean := False;
      Privileged     : Boolean := False;
      CPU_Shares     : Natural := 0;
      --  0 keeps the default
      Set_Pids_Limit : Boolean := False;
      Pids_Limit     : Long_Long_Integer := 0;
      --  -1 is unlimited
      Restart_Policy : Unbounded_String;
      --  "", "no", "always", "on-failure" or "unless-stopped"
   end record;

   function To_JSON (Item : Spec) return String;
   --  The SpecGenerator which Create sends

   function Create (Conn : Connection; Item : Spec) return String;
   --  Create the container and return its ID

   function Run (Conn : Connection; Item : Spec) return String;
   --  Create the container, start it and return its ID

   --  Output and usage

   function Logs (Conn : Connection; Name : String; Tail : Natural := 0) return String;
   --  The stdout and stderr of the container, interleaved; with Tail, only its last lines

   function Demultiplex (Data : String) return String;
   --  The payload of the frames in which podman sends the output of a container without a TTY

   type Stats is record
      CPU       : Long_Float := 0.0;
      --  Percent of one CPU
      Mem_Perc  : Long_Float := 0.0;
      Mem_Usage : Long_Long_Integer := 0;
      Mem_Limit : Long_Long_Integer := 0;
   end record;

   function Get_Stats (Conn : Connection; Name : String) return Stats;
   --  One sample of the usage of a running container

   function Parse_Stats (Text : String) return Stats;

end Podman.Containers;
