--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Characters.Handling;
with Ada.Exceptions;
with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with GNAT.Sockets;
with GNATCOLL.JSON;

with Podman.JSON_Fields;

package body Podman.HTTP is

   use Ada.Streams;
   use GNAT.Sockets;

   CRLF : constant String := ASCII.CR & ASCII.LF;

   Max_Line : constant := 65_536;

   function Encode (Value : String) return String is
      Hex    : constant String := "0123456789ABCDEF";
      Result : Unbounded_String;
   begin
      for C of Value loop
         if C in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '-' | '_' | '.' | '~' then
            Append (Result, C);
         else
            Append (Result, '%');
            Append (Result, Hex (Character'Pos (C) / 16 + 1));
            Append (Result, Hex (Character'Pos (C) mod 16 + 1));
         end if;
      end loop;
      return To_String (Result);
   end Encode;

   type Reader is limited record
      Socket : Socket_Type := No_Socket;
      Buffer : Stream_Element_Array (1 .. 16_384);
      First  : Stream_Element_Offset := 1;
      Last   : Stream_Element_Offset := 0;
      At_End : Boolean := False;
   end record;

   procedure Fill (R : in out Reader) is
   begin
      if R.First > R.Last and then not R.At_End then
         Receive_Socket (R.Socket, R.Buffer, R.Last);
         R.First := R.Buffer'First;
         R.At_End := R.Last < R.First;
      end if;
   exception
      when E : Socket_Error =>
         raise Transport_Error with
           "receiving from podman: " & Ada.Exceptions.Exception_Message (E);
   end Fill;

   function Take (R : in out Reader; Max : Stream_Element_Count) return String is
   begin
      Fill (R);
      if R.At_End then
         return "";
      end if;
      declare
         Count  : constant Stream_Element_Count :=
           Stream_Element_Count'Min (Max, R.Last - R.First + 1);
         Result : String (1 .. Natural (Count));
      begin
         for I in Result'Range loop
            Result (I) := Character'Val (R.Buffer (R.First + Stream_Element_Offset (I) - 1));
         end loop;
         R.First := R.First + Count;
         return Result;
      end;
   end Take;

   function Read_Line (R : in out Reader) return String is
      Line : Unbounded_String;
   begin
      loop
         Fill (R);
         if R.At_End then
            raise Transport_Error with "podman closed the connection in the middle of a reply";
         end if;
         declare
            C : constant Character := Character'Val (R.Buffer (R.First));
         begin
            R.First := R.First + 1;
            exit when C = ASCII.LF;
            if C /= ASCII.CR then
               Append (Line, C);
            end if;
         end;
         if Length (Line) > Max_Line then
            raise Transport_Error with "line too long in the reply of podman";
         end if;
      end loop;
      return To_String (Line);
   end Read_Line;

   procedure Send (Socket : Socket_Type; Data : String) is
      Elements : Stream_Element_Array (1 .. Stream_Element_Offset (Data'Length));
      First    : Stream_Element_Offset := Elements'First;
      Last     : Stream_Element_Offset;
   begin
      for I in Data'Range loop
         Elements (Stream_Element_Offset (I - Data'First + 1)) := Character'Pos (Data (I));
      end loop;
      while First <= Elements'Last loop
         Send_Socket (Socket, Elements (First .. Elements'Last), Last);
         if Last < First then
            raise Transport_Error with "podman closed the connection while sending";
         end if;
         First := Last + 1;
      end loop;
   exception
      when E : Socket_Error =>
         raise Transport_Error with "sending to podman: " & Ada.Exceptions.Exception_Message (E);
   end Send;

   function Lower (S : String) return String renames Ada.Characters.Handling.To_Lower;

   Blanks : constant Ada.Strings.Maps.Character_Set :=
     Ada.Strings.Maps.To_Set (" " & ASCII.HT & ASCII.CR & ASCII.LF);

   function Trim (S : String) return String is (Ada.Strings.Fixed.Trim (S, Blanks, Blanks));

   function Parse_Count (Text : String; Base : Positive) return Stream_Element_Count is
      Value : Stream_Element_Count := 0;
      Digit : Natural;
   begin
      if Text'Length = 0 then
         raise Transport_Error with "missing length in the reply of podman";
      end if;
      for C of Text loop
         case C is
            when '0' .. '9' => Digit := Character'Pos (C) - Character'Pos ('0');
            when 'a' .. 'f' => Digit := Character'Pos (C) - Character'Pos ('a') + 10;
            when 'A' .. 'F' => Digit := Character'Pos (C) - Character'Pos ('A') + 10;
            when others => Digit := Base;
         end case;
         if Digit >= Base or else Value > Stream_Element_Count'Last / 16 then
            raise Transport_Error with "invalid length in the reply of podman: " & Text;
         end if;
         Value := Value * Stream_Element_Count (Base) + Stream_Element_Count (Digit);
      end loop;
      return Value;
   end Parse_Count;

   procedure Perform
     (Conn         : Connection;
      Verb         : Method;
      Endpoint     : String;
      On_Data      : access procedure (Data : String);
      Result       : out Response;
      Content      : String;
      Content_Type : String;
      Headers      : String_Maps.Map)
   is
      R : Reader;

      Chunked        : Boolean := False;
      Content_Length : Stream_Element_Count := 0;
      Has_Length     : Boolean := False;

      procedure Deliver (Data : String) is
      begin
         if Data'Length = 0 then
            return;
         elsif On_Data /= null and then Succeeded (Result) then
            On_Data (Data);
         else
            Append (Result.Data, Data);
         end if;
      end Deliver;

      procedure Read_Exactly (Count : Stream_Element_Count) is
         Left : Stream_Element_Count := Count;
      begin
         while Left > 0 loop
            declare
               Data : constant String := Take (R, Left);
            begin
               if Data'Length = 0 then
                  raise Transport_Error with
                    "podman closed the connection in the middle of a reply";
               end if;
               Left := Left - Data'Length;
               Deliver (Data);
            end;
         end loop;
      end Read_Exactly;

      procedure Read_Status is
         Line  : constant String := Read_Line (R);
         Space : constant Natural := Ada.Strings.Fixed.Index (Line, " ");
      begin
         if Line'Length < 12 or else Line (Line'First .. Line'First + 4) /= "HTTP/"
           or else Space = 0 or else Space + 3 > Line'Last
         then
            raise Transport_Error with "invalid status line from podman: " & Line;
         end if;
         Result.Status := Natural (Parse_Count (Line (Space + 1 .. Space + 3), 10));
      end Read_Status;

      procedure Read_Headers is
      begin
         loop
            declare
               Line  : constant String := Read_Line (R);
               Colon : constant Natural := Ada.Strings.Fixed.Index (Line, ":");
            begin
               exit when Line'Length = 0;
               if Colon > 0 then
                  declare
                     Name  : constant String := Lower (Trim (Line (Line'First .. Colon - 1)));
                     Value : constant String := Trim (Line (Colon + 1 .. Line'Last));
                  begin
                     if Name = "content-length" then
                        Content_Length := Parse_Count (Value, 10);
                        Has_Length := True;
                     elsif Name = "transfer-encoding" then
                        Chunked := Ada.Strings.Fixed.Index (Lower (Value), "chunked") > 0;
                     elsif Name = "content-type" then
                        Result.Content_Type := To_Unbounded_String (Value);
                     end if;
                  end;
               end if;
            end;
         end loop;
      end Read_Headers;

      procedure Read_Chunks is
      begin
         loop
            declare
               Line      : constant String := Read_Line (R);
               Extension : constant Natural := Ada.Strings.Fixed.Index (Line, ";");
               Size      : constant Stream_Element_Count :=
                 Parse_Count (Trim (if Extension = 0 then Line
                                    else Line (Line'First .. Extension - 1)), 16);
            begin
               if Size = 0 then
                  while Read_Line (R)'Length > 0 loop
                     null;
                  end loop;
                  exit;
               end if;
               Read_Exactly (Size);
               if Read_Line (R)'Length /= 0 then
                  raise Transport_Error with "invalid chunk in the reply of podman";
               end if;
            end;
         end loop;
      end Read_Chunks;

      Message : Unbounded_String;
   begin
      Result := (others => <>);

      Append (Message, Verb'Image & " " & Libpod_Path (Endpoint) & " HTTP/1.1" & CRLF);
      Append (Message, "Host: d" & CRLF & "User-Agent: podman-ada" & CRLF);
      Append (Message, "Connection: close" & CRLF);
      for Position in Headers.Iterate loop
         Append (Message,
                 String_Maps.Key (Position) & ": " & String_Maps.Element (Position) & CRLF);
      end loop;
      if Content'Length > 0 or else Verb in POST | PUT then
         Append (Message, "Content-Type: " & Content_Type & CRLF);
         Append (Message, "Content-Length: " & Trim (Natural'Image (Content'Length)) & CRLF);
      end if;
      Append (Message, CRLF);

      begin
         Create_Socket (R.Socket, Family_Unix, Socket_Stream);
         if Conn.Timeout > 0.0 then
            Set_Socket_Option (R.Socket, Socket_Level, (Receive_Timeout, Conn.Timeout));
            Set_Socket_Option (R.Socket, Socket_Level, (Send_Timeout, Conn.Timeout));
         end if;
         Connect_Socket (R.Socket, Unix_Socket_Address (Socket_Path (Conn)));
      exception
         when E : Socket_Error =>
            if R.Socket /= No_Socket then
               Close_Socket (R.Socket);
               R.Socket := No_Socket;
            end if;
            raise Transport_Error with "connecting to " & Socket_Path (Conn) & ": "
              & Ada.Exceptions.Exception_Message (E);
      end;

      Send (R.Socket, To_String (Message) & Content);

      loop
         Read_Status;
         Read_Headers;
         exit when Result.Status >= 200;
      end loop;

      if Verb = HEAD or else Result.Status in 204 | 304 then
         null;
      elsif Chunked then
         Read_Chunks;
      elsif Has_Length then
         Read_Exactly (Content_Length);
      else
         loop
            declare
               Data : constant String := Take (R, R.Buffer'Length);
            begin
               exit when Data'Length = 0;
               Deliver (Data);
            end;
         end loop;
      end if;

      Close_Socket (R.Socket);
   exception
      when others =>
         if R.Socket /= No_Socket then
            begin
               Close_Socket (R.Socket);
            exception
               when Socket_Error => null;
            end;
         end if;
         raise;
   end Perform;

   function Request
     (Conn         : Connection;
      Verb         : Method;
      Endpoint     : String;
      Content      : String := "";
      Content_Type : String := "application/json";
      Headers      : String_Maps.Map := String_Maps.Empty_Map) return Response is
   begin
      return Result : Response do
         Perform (Conn, Verb, Endpoint, null, Result, Content, Content_Type, Headers);
      end return;
   end Request;

   procedure Request
     (Conn         : Connection;
      Verb         : Method;
      Endpoint     : String;
      On_Data      : not null access procedure (Data : String);
      Result       : out Response;
      Content      : String := "";
      Content_Type : String := "application/json";
      Headers      : String_Maps.Map := String_Maps.Empty_Map) is
   begin
      Perform (Conn, Verb, Endpoint, On_Data, Result, Content, Content_Type, Headers);
   end Request;

   function Error_Message (Reply : Response) return String is
      use GNATCOLL.JSON;
      Body_Text : constant String := To_String (Reply.Data);
      Parsed    : constant Read_Result := Read (Body_Text);
   begin
      if Parsed.Success then
         declare
            Message : constant String := JSON_Fields.Text (Parsed.Value, "message");
         begin
            if Message'Length > 0 then
               return Message;
            end if;
         end;
      end if;
      if Body_Text'Length > 0 then
         return Trim (Body_Text);
      end if;
      return "HTTP status" & Reply.Status'Image;
   end Error_Message;

   procedure Check (Reply : Response) is
   begin
      case Reply.Status is
         when 200 .. 299 | 304 =>
            null;
         when 404 =>
            raise Not_Found_Error with Error_Message (Reply);
         when 409 =>
            raise Conflict_Error with Error_Message (Reply);
         when others =>
            raise API_Error with Error_Message (Reply);
      end case;
   end Check;

end Podman.HTTP;
