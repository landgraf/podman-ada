--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package Podman.Images is

   use Ada.Strings.Unbounded;

   type Summary is record
      Id        : Unbounded_String;
      Repo_Tags : String_Vectors.Vector;
      --  Empty for dangling images
      Created   : Long_Long_Integer := 0;
      --  Seconds since the epoch
      Size      : Long_Long_Integer := 0;
   end record;

   package Summary_Vectors is new Ada.Containers.Vectors (Positive, Summary);

   function List (Conn : Connection; All_Images : Boolean := False) return Summary_Vectors.Vector;
   --  Without All_Images, intermediate layers are left out

   function Parse_List (Text : String) return Summary_Vectors.Vector;

   function Exists (Conn : Connection; Name : String) return Boolean;

   type Credentials is record
      Username : Unbounded_String;
      Password : Unbounded_String;
   end record;

   No_Credentials : constant Credentials := (others => <>);

   function Auth_Header (Auth : Credentials) return String;
   --  The value of X-Registry-Auth: the credentials in JSON, in base64url

   function Pull
     (Conn       : Connection;
      Reference  : String;
      Auth       : Credentials := No_Credentials;
      TLS_Verify : Boolean := True;
      Progress   : access procedure (Line : String) := null) return String;
   --  Pull the image even if it's present, and return its ID. Progress gets the lines of
   --  output of the pull. A failed pull raises API_Error with the message of podman. Use a
   --  Connection with a long timeout, as podman sends nothing while it checks the registry.

   procedure Remove (Conn : Connection; Name : String; Force : Boolean := False);
   --  With Force, the containers which use the image are removed too

   function Import (Conn : Connection; Reference : String; Source : String) return String;
   --  Make an image named Reference from the tarball of a root file system at Source, a path
   --  or URL which podman can read, and return its ID

end Podman.Images;
