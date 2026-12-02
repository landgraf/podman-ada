--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with AUnit.Assertions;

with Fake_Podman;
with Podman.HTTP;
with Podman.System;

package body HTTP_Tests is

   use Ada.Strings.Fixed;
   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use AUnit.Test_Cases.Registration;
   use Podman;

   CRLF : constant String := ASCII.CR & ASCII.LF;

   procedure Test_Encode (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (HTTP.Encode ("abc-XYZ_0.9~"), "abc-XYZ_0.9~", "unreserved characters");
      Assert (HTTP.Encode ("docker.io/library/alpine:3"), "docker.io%2Flibrary%2Falpine%3A3",
              "image reference");
      Assert (HTTP.Encode ("a b&c=d?"), "a%20b%26c%3Dd%3F", "query characters");
      Assert (HTTP.Parameter ("all", True), "all=true", "boolean parameter");
   end Test_Encode;

   procedure Test_Request_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Headers : String_Maps.Map;
      Reply   : HTTP.Response;
   begin
      Headers.Insert ("X-Test", "yes");
      Fake_Podman.Queue_Reply (201, "{}");
      Reply := HTTP.Request (Fake_Podman.Conn, HTTP.POST, "/things?a=1", Content => "{""x"":1}",
                             Headers => Headers);
      Assert (Reply.Status = 201, "status");
      Assert (To_String (Reply.Data), "{}", "body");
      Assert (To_String (Reply.Content_Type), "application/json", "content type");
      declare
         Sent : constant Fake_Podman.Request := Fake_Podman.Last_Request;
      begin
         Assert (To_String (Sent.Method), "POST", "method");
         Assert (To_String (Sent.Path), "/v5.0.0/libpod/things?a=1", "path");
         Assert (To_String (Sent.Content), "{""x"":1}", "content");
         Assert (Fake_Podman.Header (Sent, "content-length"), "7", "content length");
         Assert (Fake_Podman.Header (Sent, "content-type"), "application/json", "content type");
         Assert (Fake_Podman.Header (Sent, "x-test"), "yes", "extra header");
         Assert (Fake_Podman.Header (Sent, "host") /= "", "host header");
      end;
   end Test_Request_Format;

   procedure Test_GET_Has_No_Body (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Reply : HTTP.Response;
   begin
      Fake_Podman.Queue_Reply (200, "[]");
      Reply := HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x");
      Assert (Reply.Status = 200, "status");
      Assert (Fake_Podman.Header (Fake_Podman.Last_Request, "content-length"), "",
              "no content length on GET");
   end Test_GET_Has_No_Body;

   procedure Test_Chunked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Chunks : String_Vectors.Vector;
      Reply  : HTTP.Response;
   begin
      Chunks.Append ("{""a"":");
      Chunks.Append (300 * 'x');
      Chunks.Append ("}");
      Fake_Podman.Queue_Chunked (200, Chunks);
      Reply := HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x");
      Assert (To_String (Reply.Data), "{""a"":" & 300 * 'x' & "}", "joined chunks");
   end Test_Chunked;

   procedure Test_Until_Close (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Reply : HTTP.Response;
   begin
      Fake_Podman.Queue ("HTTP/1.0 200 OK" & CRLF & CRLF & "all of it");
      Reply := HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x");
      Assert (To_String (Reply.Data), "all of it", "body read until the server closes");
   end Test_Until_Close;

   procedure Test_Continue (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Reply : HTTP.Response;
   begin
      Fake_Podman.Queue ("HTTP/1.1 100 Continue" & CRLF & CRLF
                         & "HTTP/1.1 204 No Content" & CRLF & CRLF);
      Reply := HTTP.Request (Fake_Podman.Conn, HTTP.POST, "/x");
      Assert (Reply.Status = 204, "final status after 100");
   end Test_Continue;

   procedure Test_Streaming (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Received : Unbounded_String;
      Calls    : Natural := 0;

      procedure On_Data (Data : String) is
      begin
         Append (Received, Data);
         Calls := Calls + 1;
      end On_Data;

      Chunks : String_Vectors.Vector;
      Reply  : HTTP.Response;
   begin
      Chunks.Append ("one ");
      Chunks.Append ("two");
      Fake_Podman.Queue_Chunked (200, Chunks);
      HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x", On_Data'Access, Reply);
      Assert (To_String (Received), "one two", "streamed body");
      Assert (Calls >= 1, "handler called");
      Assert (Length (Reply.Data) = 0, "streamed body not kept");

      Received := Null_Unbounded_String;
      Fake_Podman.Queue_Reply (500, "{""message"":""boom""}");
      HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x", On_Data'Access, Reply);
      Assert (Length (Received) = 0, "error body not streamed");
      Assert (HTTP.Error_Message (Reply), "boom", "error body kept");
   end Test_Streaming;

   procedure Test_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      function Reply (Status : Natural; Data : String) return HTTP.Response is
        ((Status => Status, Content_Type => Null_Unbounded_String,
          Data => To_Unbounded_String (Data)));

      Error : constant String :=
        "{""cause"":""no such container"",""message"":""no container with name x"","
        & """response"":404}";
   begin
      Assert (HTTP.Error_Message (Reply (404, Error)), "no container with name x", "message");
      Assert (HTTP.Error_Message (Reply (500, "plain text" & ASCII.LF)), "plain text", "text");
      Assert (HTTP.Error_Message (Reply (502, "")), "HTTP status 502", "empty");

      HTTP.Check (Reply (200, ""));
      HTTP.Check (Reply (304, ""));

      begin
         HTTP.Check (Reply (404, Error));
         Assert (False, "404 didn't raise");
      exception
         when Not_Found_Error => null;
      end;
      begin
         HTTP.Check (Reply (409, Error));
         Assert (False, "409 didn't raise");
      exception
         when Conflict_Error => null;
      end;
      begin
         HTTP.Check (Reply (500, Error));
         Assert (False, "500 didn't raise");
      exception
         when API_Error => null;
      end;
   end Test_Errors;

   procedure Test_No_Socket (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Missing : constant Connection := Connect ("/nonexistent/podman.sock");
   begin
      Assert (not System.Ping (Missing), "ping without a server");
      declare
         Reply : constant HTTP.Response := HTTP.Request (Missing, HTTP.GET, "/x");
      begin
         Assert (False, "no exception, status" & Reply.Status'Image);
      end;
   exception
      when Transport_Error => null;
   end Test_No_Socket;

   procedure Test_Timeout (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue ("HTTP/1.1 200 OK" & CRLF & "Content-Length: 0" & CRLF & CRLF,
                         Delay_Before => 2.0);
      declare
         Reply : constant HTTP.Response :=
           HTTP.Request (Fake_Podman.Conn (Timeout => 0.3), HTTP.GET, "/x");
      begin
         Assert (False, "no timeout, status" & Reply.Status'Image);
      end;
   exception
      when Transport_Error => null;
   end Test_Timeout;

   procedure Test_Truncated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue ("HTTP/1.1 200 OK" & CRLF & "Content-Length: 10" & CRLF & CRLF & "abc");
      declare
         Reply : constant HTTP.Response := HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x");
      begin
         Assert (False, "no error, got " & To_String (Reply.Data));
      end;
   exception
      when Transport_Error => null;
   end Test_Truncated;

   procedure Test_Garbage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Queue ("SSH-2.0-OpenSSH" & CRLF & CRLF);
      declare
         Reply : constant HTTP.Response := HTTP.Request (Fake_Podman.Conn, HTTP.GET, "/x");
      begin
         Assert (False, "no error, status" & Reply.Status'Image);
      end;
   exception
      when Transport_Error => null;
   end Test_Garbage;

   procedure Test_Connect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Socket_Path (Connect ("unix:///run/podman/podman.sock")), "/run/podman/podman.sock",
              "unix URI");
      Assert (Socket_Path (Connect ("/tmp/p.sock")), "/tmp/p.sock", "plain path");
      Assert (User_Socket (1007), "unix:///run/user/1007/podman/podman.sock", "user socket");
      Assert (Timeout (With_Timeout (Connect ("/x"), 300.0)) = 300.0, "timeout");
      Assert (Short_Id ("0123456789abcdef"), "0123456789ab", "short ID");
      Assert (Short_Id ("abc"), "abc", "short ID of a short string");
      begin
         declare
            Long : constant Connection := Connect ("/" & 107 * 'x');
         begin
            Assert (False, "accepted " & Socket_Path (Long));
         end;
      exception
         when Constraint_Error => null;
      end;
      Assert (Socket_Path (Connect ("/" & 106 * 'x'))'Length = 107, "longest path");
      declare
         Bad : constant Connection := Connect ("tcp://localhost:8080");
      begin
         Assert (False, "accepted " & Socket_Path (Bad));
      end;
   exception
      when Constraint_Error => null;
   end Test_Connect;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Encode'Access, "Percent-encoding");
      Register_Routine (T, Test_Request_Format'Access, "Request line, headers and body");
      Register_Routine (T, Test_GET_Has_No_Body'Access, "GET without body");
      Register_Routine (T, Test_Chunked'Access, "Chunked reply");
      Register_Routine (T, Test_Until_Close'Access, "Reply without length");
      Register_Routine (T, Test_Continue'Access, "Interim 1xx reply");
      Register_Routine (T, Test_Streaming'Access, "Streamed body");
      Register_Routine (T, Test_Errors'Access, "Error replies");
      Register_Routine (T, Test_No_Socket'Access, "Missing socket");
      Register_Routine (T, Test_Timeout'Access, "Timeout");
      Register_Routine (T, Test_Truncated'Access, "Truncated reply");
      Register_Routine (T, Test_Garbage'Access, "Not HTTP");
      Register_Routine (T, Test_Connect'Access, "Connection settings");
   end Register_Tests;

   overriding function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("HTTP");
   end Name;

   overriding procedure Set_Up (T : in out Test) is
      pragma Unreferenced (T);
   begin
      Fake_Podman.Reset;
   end Set_Up;

end HTTP_Tests;
