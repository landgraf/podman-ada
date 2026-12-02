--  AI-Generated: written with Claude Code (Claude Opus 5.5)

--  HTTP/1.1 over the unix socket of podman. Each request uses its own connection, which the
--  server closes after the reply.

with Ada.Strings.Unbounded;

package Podman.HTTP is

   use Ada.Strings.Unbounded;

   type Method is (GET, HEAD, POST, PUT, DELETE);

   type Response is record
      Status       : Natural := 0;
      Content_Type : Unbounded_String;
      Data         : Unbounded_String;
   end record;

   function Encode (Value : String) return String;
   --  Percent-encode Value for a path segment or a query value

   function Parameter (Name : String; Value : String) return String is
     (Name & "=" & Encode (Value));
   function Parameter (Name : String; Value : Boolean) return String is
     (Name & "=" & (if Value then "true" else "false"));

   function Libpod_Path (Endpoint : String) return String is
     ("/" & API_Version & "/libpod" & Endpoint);

   function Request
     (Conn         : Connection;
      Verb         : Method;
      Endpoint     : String;
      Content      : String := "";
      Content_Type : String := "application/json";
      Headers      : String_Maps.Map := String_Maps.Empty_Map) return Response;
   --  Endpoint is the path below /libpod, with the query, e.g. "/containers/json?all=true"

   procedure Request
     (Conn         : Connection;
      Verb         : Method;
      Endpoint     : String;
      On_Data      : not null access procedure (Data : String);
      Result       : out Response;
      Content      : String := "";
      Content_Type : String := "application/json";
      Headers      : String_Maps.Map := String_Maps.Empty_Map);
   --  As above, but the body of a successful (2xx) reply goes to On_Data as it arrives instead
   --  of into Result.Data

   function Succeeded (Reply : Response) return Boolean is (Reply.Status in 200 .. 299);

   function Error_Message (Reply : Response) return String;
   --  The message of an error reply of podman, or its body if it isn't one

   procedure Check (Reply : Response);
   --  Raise the exception for the status of a failed reply

end Podman.HTTP;
