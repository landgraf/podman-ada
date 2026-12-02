--  AI-Generated: written with Claude Code (Claude Opus 5.5)

--  Client for the libpod REST API of podman, over its unix socket

with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Indefinite_Vectors;

private with Ada.Strings.Unbounded;

package Podman is

   API_Version : constant String := "v5.0.0";

   package String_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, String);
   package String_Maps is new Ada.Containers.Indefinite_Ordered_Maps (String, String);

   Transport_Error : exception;
   --  The socket can't be reached, a call timed out or the reply isn't valid HTTP

   Not_Found_Error : exception;
   --  The container, image or secret doesn't exist (404)

   Conflict_Error : exception;
   --  The object is in the wrong state for the call, e.g. killing a stopped container (409)

   API_Error : exception;
   --  Any other error which podman reports. The message of each error is podman's message.

   type Connection is private;
   --  Where podman listens. No socket stays open: every call makes its own connection, so a
   --  Connection can be shared between tasks.

   Default_Timeout : constant Duration := 60.0;

   function Connect (URI : String; Timeout : Duration := Default_Timeout) return Connection;
   --  URI is either "unix:///path/to/podman.sock" or the path of the socket, which can't be
   --  longer than 107 bytes; anything else raises Constraint_Error. Timeout applies
   --  to each read and write on the socket, so streams which keep sending, like the progress
   --  of a pull, can last longer.

   function Root_Socket return String is ("unix:///run/podman/podman.sock");
   function User_Socket (UID : Natural) return String;
   --  The sockets which podman.socket provides for root and for a user

   function Socket_Path (Conn : Connection) return String;
   function Timeout (Conn : Connection) return Duration;

   function With_Timeout (Conn : Connection; Timeout : Duration) return Connection;
   --  The same socket with another timeout

   function Short_Id (Id : String) return String;
   --  The first 12 characters of an ID, as podman shows them

private

   use Ada.Strings.Unbounded;

   type Connection is record
      Path    : Unbounded_String;
      Timeout : Duration := Default_Timeout;
   end record;

end Podman;
