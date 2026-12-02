--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with GNATCOLL.JSON;

with Podman.HTTP;
with Podman.JSON_Fields;

package body Podman.Images is

   use GNATCOLL.JSON;
   use JSON_Fields;

   Line_Ends : constant Ada.Strings.Maps.Character_Set :=
     Ada.Strings.Maps.To_Set (" " & ASCII.CR & ASCII.LF);

   function Parse_List (Text : String) return Summary_Vectors.Vector is
      Value  : constant JSON_Value := Parse (Text);
      Result : Summary_Vectors.Vector;
   begin
      if Value.Kind /= JSON_Array_Type then
         raise API_Error with "podman didn't list images in an array";
      end if;
      declare
         Items : constant JSON_Array := Get (Value);
      begin
         for Index in 1 .. Length (Items) loop
            declare
               Item : constant JSON_Value := Get (Items, Index);
            begin
               Result.Append
                 (Summary'(Id        => To_Unbounded_String (JSON_Fields.Text (Item, "Id")),
                   Repo_Tags => Texts (Item, "RepoTags"),
                   Created   => Number (Item, "Created"),
                   Size      => Number (Item, "Size")));
            end;
         end loop;
      end;
      return Result;
   end Parse_List;

   function List (Conn : Connection; All_Images : Boolean := False) return Summary_Vectors.Vector is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.GET, "/images/json?" & HTTP.Parameter ("all", All_Images));
   begin
      HTTP.Check (Reply);
      return Parse_List (To_String (Reply.Data));
   end List;

   function Exists (Conn : Connection; Name : String) return Boolean is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.GET, "/images/" & HTTP.Encode (Name) & "/exists");
   begin
      if Reply.Status = 404 then
         return False;
      end if;
      HTTP.Check (Reply);
      return True;
   end Exists;

   function Base64_URL (Data : String) return String is
      Alphabet : constant String :=
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
      Result   : Unbounded_String;
      Position : Natural := Data'First;
   begin
      while Position <= Data'Last loop
         declare
            Count : constant Positive := Natural'Min (3, Data'Last - Position + 1);
            Group : Natural := 0;
         begin
            for I in 0 .. 2 loop
               Group := Group * 256
                 + (if I < Count then Character'Pos (Data (Position + I)) else 0);
            end loop;
            for I in 0 .. 3 loop
               if I <= Count then
                  Append (Result, Alphabet ((Group / 64 ** (3 - I)) mod 64 + 1));
               else
                  Append (Result, '=');
               end if;
            end loop;
            Position := Position + Count;
         end;
      end loop;
      return To_String (Result);
   end Base64_URL;

   function Auth_Header (Auth : Credentials) return String is
      Value : constant JSON_Value := Create_Object;
   begin
      Value.Set_Field ("username", To_String (Auth.Username));
      Value.Set_Field ("password", To_String (Auth.Password));
      return Base64_URL (Write (Value));
   end Auth_Header;

   function Pull
     (Conn       : Connection;
      Reference  : String;
      Auth       : Credentials := No_Credentials;
      TLS_Verify : Boolean := True;
      Progress   : access procedure (Line : String) := null) return String
   is
      Pending : Unbounded_String;
      Id      : Unbounded_String;
      Failure : Unbounded_String;

      procedure Handle_Line (Line : String) is
      begin
         if Ada.Strings.Fixed.Trim (Line, Ada.Strings.Both)'Length = 0 then
            return;
         end if;
         declare
            Report : constant JSON_Value := Parse (Line);
            Stream : constant String := JSON_Fields.Text (Report, "stream");
            Error  : constant String := JSON_Fields.Text (Report, "error");
            Image  : constant String := JSON_Fields.Text (Report, "id");
         begin
            if Stream'Length > 0 and then Progress /= null then
               Progress (Ada.Strings.Fixed.Trim (Stream, Ada.Strings.Maps.Null_Set, Line_Ends));
            end if;
            if Error'Length > 0 then
               Failure := To_Unbounded_String (Error);
            end if;
            if Image'Length > 0 then
               Id := To_Unbounded_String (Image);
            end if;
         end;
      end Handle_Line;

      procedure On_Data (Data : String) is
         Newline : Natural;
      begin
         Append (Pending, Data);
         loop
            Newline := Index (Pending, "" & ASCII.LF);
            exit when Newline = 0;
            Handle_Line (Slice (Pending, 1, Newline - 1));
            Delete (Pending, 1, Newline);
         end loop;
      end On_Data;

      Headers : String_Maps.Map;
      Reply   : HTTP.Response;
   begin
      if Auth /= No_Credentials then
         Headers.Insert ("X-Registry-Auth", Auth_Header (Auth));
      end if;
      HTTP.Request
        (Conn, HTTP.POST,
         "/images/pull?" & HTTP.Parameter ("reference", Reference) & "&policy=always"
         & (if TLS_Verify then "" else "&" & HTTP.Parameter ("tlsVerify", False)),
         On_Data'Access, Reply, Headers => Headers);
      HTTP.Check (Reply);
      Handle_Line (To_String (Pending));

      if Length (Failure) > 0 then
         raise API_Error with To_String (Failure);
      elsif Length (Id) = 0 then
         raise API_Error with "podman didn't report the image of " & Reference;
      end if;
      return To_String (Id);
   end Pull;

   procedure Remove (Conn : Connection; Name : String; Force : Boolean := False) is
   begin
      HTTP.Check
        (HTTP.Request (Conn, HTTP.DELETE,
                      "/images/" & HTTP.Encode (Name) & "?" & HTTP.Parameter ("force", Force)));
   end Remove;

   function Import (Conn : Connection; Reference : String; Source : String) return String is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.POST,
                      "/images/import?" & HTTP.Parameter ("reference", Reference)
                      & "&" & HTTP.Parameter ("URL", Source),
                      Content_Type => "application/x-tar");
   begin
      HTTP.Check (Reply);
      return JSON_Fields.Text (Parse (To_String (Reply.Data)), "Id");
   end Import;

end Podman.Images;
