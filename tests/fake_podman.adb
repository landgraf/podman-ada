--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Characters.Handling;
with Ada.Containers.Vectors;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with GNAT.OS_Lib;
with GNAT.Sockets;

package body Fake_Podman is

   use GNAT.Sockets;

   CRLF : constant String := ASCII.CR & ASCII.LF;

   type Canned is record
      Raw          : Unbounded_String;
      Delay_Before : Duration := 0.0;
   end record;

   package Canned_Vectors is new Ada.Containers.Vectors (Positive, Canned);
   package Request_Vectors is new Ada.Containers.Vectors (Positive, Request);

   protected State is
      procedure Push (Item : Canned);
      procedure Pop (Item : out Canned; Found : out Boolean);
      procedure Log (Item : Request);
      function Count return Natural;
      function Get (Index : Positive) return Request;
      procedure Clear;
      procedure Set_Path (Value : String);
      function Get_Path return String;
      procedure Set_Stopping;
      function Is_Stopping return Boolean;
   private
      Replies  : Canned_Vectors.Vector;
      Requests : Request_Vectors.Vector;
      Socket   : Unbounded_String;
      Stopping : Boolean := False;
   end State;

   protected body State is
      procedure Push (Item : Canned) is
      begin
         Replies.Append (Item);
      end Push;

      procedure Pop (Item : out Canned; Found : out Boolean) is
      begin
         Found := not Replies.Is_Empty;
         if Found then
            Item := Replies.First_Element;
            Replies.Delete_First;
         end if;
      end Pop;

      procedure Log (Item : Request) is
      begin
         Requests.Append (Item);
      end Log;

      function Count return Natural is (Natural (Requests.Length));

      function Get (Index : Positive) return Request is (Requests (Index));

      procedure Clear is
      begin
         Replies.Clear;
         Requests.Clear;
      end Clear;

      procedure Set_Path (Value : String) is
      begin
         Socket := To_Unbounded_String (Value);
      end Set_Path;

      function Get_Path return String is (To_String (Socket));

      procedure Set_Stopping is
      begin
         Stopping := True;
      end Set_Stopping;

      function Is_Stopping return Boolean is (Stopping);
   end State;

   function Read_Line (Channel : Stream_Access) return String is
      Line : Unbounded_String;
      C    : Character;
   begin
      loop
         Character'Read (Channel, C);
         exit when C = ASCII.LF;
         if C /= ASCII.CR then
            Append (Line, C);
         end if;
      end loop;
      return To_String (Line);
   end Read_Line;

   procedure Serve (Client : Socket_Type) is
      Channel : Stream_Access := Stream (Client);
      Item    : Request;
      Length  : Natural := 0;
      Reply   : Canned;
      Found   : Boolean;
   begin
      declare
         Line   : constant String := Read_Line (Channel);
         First  : constant Natural := Ada.Strings.Fixed.Index (Line, " ");
         Second : constant Natural := Ada.Strings.Fixed.Index (Line, " ", First + 1);
      begin
         Item.Method := To_Unbounded_String (Line (Line'First .. First - 1));
         Item.Path := To_Unbounded_String (Line (First + 1 .. Second - 1));
      end;
      loop
         declare
            Line  : constant String := Read_Line (Channel);
            Colon : constant Natural := Ada.Strings.Fixed.Index (Line, ":");
         begin
            exit when Line'Length = 0;
            declare
               Name  : constant String :=
                 Ada.Characters.Handling.To_Lower (Line (Line'First .. Colon - 1));
               Value : constant String :=
                 Ada.Strings.Fixed.Trim (Line (Colon + 1 .. Line'Last), Ada.Strings.Both);
            begin
               Item.Headers.Include (Name, Value);
               if Name = "content-length" then
                  Length := Natural'Value (Value);
               end if;
            end;
         end;
      end loop;
      declare
         Content : String (1 .. Length);
      begin
         String'Read (Channel, Content);
         Item.Content := To_Unbounded_String (Content);
      end;
      State.Log (Item);

      State.Pop (Reply, Found);
      if not Found then
         Reply.Raw := To_Unbounded_String
           ("HTTP/1.1 500 Internal Server Error" & CRLF & "Content-Length: 0" & CRLF & CRLF);
      end if;
      delay Reply.Delay_Before;
      begin
         String'Write (Channel, To_String (Reply.Raw));
      exception
         when Socket_Error => null;
      end;
      Free (Channel);
   end Serve;

   task Server is
      entry Run;
      entry Listening;
   end Server;

   task body Server is
      Listener : Socket_Type;
      Client   : Socket_Type;
      Address  : Sock_Addr_Type;
   begin
      select
         accept Run;
      or
         terminate;
      end select;

      Create_Socket (Listener, Family_Unix, Socket_Stream);
      Bind_Socket (Listener, Unix_Socket_Address (State.Get_Path));
      Listen_Socket (Listener);
      accept Listening;
      loop
         Accept_Socket (Listener, Client, Address);
         exit when State.Is_Stopping;
         begin
            Serve (Client);
         exception
            when E : others =>
               Ada.Text_IO.Put_Line
                 (Ada.Text_IO.Standard_Error,
                  "fake podman: " & Ada.Exceptions.Exception_Information (E));
         end;
         Close_Socket (Client);
      end loop;
      Close_Socket (Client);
      Close_Socket (Listener);
   end Server;

   procedure Delete_Socket (Socket_Path : String) is
      Deleted : Boolean;
   begin
      GNAT.OS_Lib.Delete_File (Socket_Path, Deleted);
   end Delete_Socket;

   procedure Start (Socket_Path : String) is
   begin
      Delete_Socket (Socket_Path);
      State.Set_Path (Socket_Path);
      Server.Run;
      Server.Listening;
   end Start;

   procedure Stop is
      Socket : Socket_Type;
   begin
      State.Set_Stopping;
      Create_Socket (Socket, Family_Unix, Socket_Stream);
      Connect_Socket (Socket, Unix_Socket_Address (Path));
      Close_Socket (Socket);
      while not Server'Terminated loop
         delay 0.01;
      end loop;
      Delete_Socket (Path);
   end Stop;

   function Conn (Timeout : Duration := 5.0) return Podman.Connection is
     (Podman.Connect ("unix://" & Path, Timeout));

   function Path return String is (State.Get_Path);

   procedure Reset is
   begin
      State.Clear;
   end Reset;

   procedure Queue (Raw : String; Delay_Before : Duration := 0.0) is
   begin
      State.Push ((To_Unbounded_String (Raw), Delay_Before));
   end Queue;

   function Image (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Left));

   procedure Queue_Reply
     (Status       : Natural;
      Content      : String := "";
      Content_Type : String := "application/json") is
   begin
      Queue ("HTTP/1.1 " & Image (Status) & " Whatever" & CRLF
             & "Content-Type: " & Content_Type & CRLF
             & "Content-Length: " & Image (Content'Length) & CRLF
             & CRLF & Content);
   end Queue_Reply;

   procedure Queue_Chunked (Status : Natural; Chunks : Podman.String_Vectors.Vector) is
      Hex : constant String := "0123456789abcdef";

      function To_Hex (N : Natural) return String is
        (if N < 16 then "" & Hex (N + 1) else To_Hex (N / 16) & Hex (N mod 16 + 1));

      Raw : Unbounded_String;
   begin
      Append (Raw, "HTTP/1.1 " & Image (Status) & " Whatever" & CRLF
              & "Content-Type: application/json" & CRLF
              & "Transfer-Encoding: chunked" & CRLF & CRLF);
      for Chunk of Chunks loop
         Append (Raw, To_Hex (Chunk'Length) & CRLF & Chunk & CRLF);
      end loop;
      Append (Raw, "0" & CRLF & CRLF);
      Queue (To_String (Raw));
   end Queue_Chunked;

   function Request_Count return Natural is (State.Count);

   function Get_Request (Index : Positive) return Request is (State.Get (Index));

   function Last_Request return Request is (State.Get (State.Count));

   function Header (Item : Request; Name : String) return String is
     (if Item.Headers.Contains (Name) then Item.Headers (Name) else "");

end Fake_Podman;
