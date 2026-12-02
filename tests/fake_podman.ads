--  AI-Generated: written with Claude Code (Claude Opus 5.5)

--  A server on a unix socket which records each request and sends the replies which the test
--  queued, in order

with Ada.Strings.Unbounded;

with Podman;

package Fake_Podman is

   use Ada.Strings.Unbounded;

   type Request is record
      Method  : Unbounded_String;
      Path    : Unbounded_String;
      Headers : Podman.String_Maps.Map;
      --  Names in lower case
      Content : Unbounded_String;
   end record;

   procedure Start (Socket_Path : String);
   procedure Stop;

   function Conn (Timeout : Duration := 5.0) return Podman.Connection;
   function Path return String;

   procedure Reset;
   --  Forget the requests and the queued replies

   procedure Queue (Raw : String; Delay_Before : Duration := 0.0);
   --  Send Raw as the reply to the next request, after waiting Delay_Before

   procedure Queue_Reply
     (Status       : Natural;
      Content      : String := "";
      Content_Type : String := "application/json");

   procedure Queue_Chunked (Status : Natural; Chunks : Podman.String_Vectors.Vector);

   function Request_Count return Natural;
   function Get_Request (Index : Positive) return Request;
   function Last_Request return Request;

   function Header (Item : Request; Name : String) return String;

end Fake_Podman;
