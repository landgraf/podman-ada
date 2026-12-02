--  AI-Generated: written with Claude Code (Claude Opus 5.5)

with Ada.Strings.Fixed;

with Podman.HTTP;
with Podman.JSON_Fields;

package body Podman.Containers is

   use GNATCOLL.JSON;
   use JSON_Fields;

   function Path (Name : String; Action : String := "") return String is
     ("/containers/" & HTTP.Encode (Name) & Action);

   function Image_Of (N : Integer) return String is
     (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Left));

   function U (S : String) return Unbounded_String renames To_Unbounded_String;

   function Parse_List (Text : String) return Summary_Vectors.Vector is
      Value  : constant JSON_Value := Parse (Text);
      Result : Summary_Vectors.Vector;
   begin
      if Value.Kind /= JSON_Array_Type then
         raise API_Error with "podman didn't list containers in an array";
      end if;
      declare
         Items : constant JSON_Array := Get (Value);
      begin
         for Index in 1 .. Length (Items) loop
            declare
               Item : constant JSON_Value := Get (Items, Index);
            begin
               Result.Append
                 (Summary'(Id       => U (JSON_Fields.Text (Item, "Id")),
                   Names    => Texts (Item, "Names"),
                   Image    => U (JSON_Fields.Text (Item, "Image")),
                   Image_Id => U (JSON_Fields.Text (Item, "ImageID")),
                   State    => U (JSON_Fields.Text (Item, "State")),
                   Created  => U (JSON_Fields.Text (Item, "Created"))));
            end;
         end loop;
      end;
      return Result;
   end Parse_List;

   function List
     (Conn : Connection; All_Containers : Boolean := False) return Summary_Vectors.Vector
   is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.GET, "/containers/json?" & HTTP.Parameter ("all", All_Containers));
   begin
      HTTP.Check (Reply);
      return Parse_List (To_String (Reply.Data));
   end List;

   function Parse_Info (Text : String) return Info is
      Value  : constant JSON_Value := Parse (Text);
      Config : constant JSON_Value := Field (Value, "Config");
      State  : constant JSON_Value := Field (Value, "State");
   begin
      if Value.Kind /= JSON_Object_Type then
         raise API_Error with "podman didn't describe the container in an object";
      end if;
      return
        (Id         => U (JSON_Fields.Text (Value, "Id")),
         Name       => U (JSON_Fields.Text (Value, "Name")),
         Image      => U (JSON_Fields.Text (Config, "Image")),
         Image_Id   => U (JSON_Fields.Text (Value, "Image")),
         Status     => U (JSON_Fields.Text (State, "Status")),
         Running    => Flag (State, "Running"),
         Started_At => U (JSON_Fields.Text (State, "StartedAt")),
         Created    => U (JSON_Fields.Text (Value, "Created")),
         Tty        => Flag (Config, "Tty"),
         Env        => Texts (Config, "Env"),
         Raw        => Value);
   end Parse_Info;

   function Inspect (Conn : Connection; Name : String) return Info is
      Reply : constant HTTP.Response := HTTP.Request (Conn, HTTP.GET, Path (Name, "/json"));
   begin
      HTTP.Check (Reply);
      return Parse_Info (To_String (Reply.Data));
   end Inspect;

   function Exists (Conn : Connection; Name : String) return Boolean is
      Reply : constant HTTP.Response := HTTP.Request (Conn, HTTP.GET, Path (Name, "/exists"));
   begin
      if Reply.Status = 404 then
         return False;
      end if;
      HTTP.Check (Reply);
      return True;
   end Exists;

   function Find_Env (Item : Info; Key : String) return Natural is
      Prefix : constant String := Key & "=";
   begin
      for Index in Item.Env.First_Index .. Item.Env.Last_Index loop
         declare
            Variable : constant String := Item.Env (Index);
         begin
            if Variable'Length >= Prefix'Length
              and then Variable (Variable'First .. Variable'First + Prefix'Length - 1) = Prefix
            then
               return Index;
            end if;
         end;
      end loop;
      return 0;
   end Find_Env;

   function Env_Value (Item : Info; Key : String) return String is
      Index : constant Natural := Find_Env (Item, Key);
   begin
      if Index = 0 then
         return "";
      end if;
      declare
         Variable : constant String := Item.Env (Index);
      begin
         return Variable (Variable'First + Key'Length + 1 .. Variable'Last);
      end;
   end Env_Value;

   function Has_Env (Item : Info; Key : String) return Boolean is (Find_Env (Item, Key) /= 0);

   function Timeout_Query (Timeout : Integer) return String is
     (if Timeout < 0 then "" else "?" & HTTP.Parameter ("t", Image_Of (Timeout)));

   procedure Start (Conn : Connection; Name : String) is
   begin
      HTTP.Check (HTTP.Request (Conn, HTTP.POST, Path (Name, "/start")));
   end Start;

   procedure Stop (Conn : Connection; Name : String; Timeout : Integer := Default_Stop_Timeout) is
   begin
      HTTP.Check (HTTP.Request (Conn, HTTP.POST, Path (Name, "/stop") & Timeout_Query (Timeout)));
   end Stop;

   procedure Restart (Conn : Connection; Name : String; Timeout : Integer := Default_Stop_Timeout)
   is
   begin
      HTTP.Check
        (HTTP.Request (Conn, HTTP.POST, Path (Name, "/restart") & Timeout_Query (Timeout)));
   end Restart;

   procedure Kill (Conn : Connection; Name : String; Signal : String := "SIGKILL") is
   begin
      HTTP.Check
        (HTTP.Request (Conn, HTTP.POST, Path (Name, "/kill?" & HTTP.Parameter ("signal", Signal))));
   end Kill;

   procedure Remove (Conn : Connection; Name : String; Force : Boolean := False) is
   begin
      HTTP.Check
        (HTTP.Request (Conn, HTTP.DELETE, Path (Name, "?" & HTTP.Parameter ("force", Force))));
   end Remove;

   function To_JSON (Item : Spec) return String is
      Result : constant JSON_Value := Create_Object;

      function Namespace (Mode : String) return JSON_Value is
         Value : constant JSON_Value := Create_Object;
      begin
         Value.Set_Field ("nsmode", Mode);
         return Value;
      end Namespace;

   begin
      Result.Set_Field ("image", To_String (Item.Image));
      if Length (Item.Name) > 0 then
         Result.Set_Field ("name", To_String (Item.Name));
      end if;
      if not Item.Env.Is_Empty then
         Result.Set_Field ("env", To_JSON (Item.Env));
      end if;
      if not Item.Annotations.Is_Empty then
         Result.Set_Field ("annotations", To_JSON (Item.Annotations));
      end if;
      if not Item.Cap_Add.Is_Empty then
         Result.Set_Field ("cap_add", To_JSON (Item.Cap_Add));
      end if;

      if not Item.Devices.Is_Empty then
         declare
            Devices : JSON_Array;
         begin
            for Device of Item.Devices loop
               declare
                  Value : constant JSON_Value := Create_Object;
               begin
                  Value.Set_Field ("path", Device);
                  Append (Devices, Value);
               end;
            end loop;
            Result.Set_Field ("devices", Devices);
         end;
      end if;

      if not Item.Mounts.Is_Empty then
         declare
            Mounts : JSON_Array;
         begin
            for M of Item.Mounts loop
               declare
                  Value   : constant JSON_Value := Create_Object;
                  Options : JSON_Array;
               begin
                  Value.Set_Field ("type", "bind");
                  Value.Set_Field ("source", To_String (M.Source));
                  Value.Set_Field ("destination", To_String (M.Destination));
                  Append (Options, Create (String'("rbind")));
                  Append (Options, Create (String'(if M.Read_Only then "ro" else "rw")));
                  Value.Set_Field ("options", Options);
                  Append (Mounts, Value);
               end;
            end loop;
            Result.Set_Field ("mounts", Mounts);
         end;
      end if;

      if Item.Host_Network then
         Result.Set_Field ("netns", Namespace ("host"));
      end if;
      if Item.Host_IPC then
         Result.Set_Field ("ipcns", Namespace ("host"));
      end if;
      if Item.Privileged then
         Result.Set_Field ("privileged", True);
      end if;

      if Item.CPU_Shares > 0 or else Item.Set_Pids_Limit then
         declare
            Limits : constant JSON_Value := Create_Object;
         begin
            if Item.CPU_Shares > 0 then
               declare
                  CPU : constant JSON_Value := Create_Object;
               begin
                  CPU.Set_Field ("shares", Item.CPU_Shares);
                  Limits.Set_Field ("cpu", CPU);
               end;
            end if;
            if Item.Set_Pids_Limit then
               declare
                  Pids : constant JSON_Value := Create_Object;
               begin
                  Pids.Set_Field ("limit", Create (Item.Pids_Limit));
                  Limits.Set_Field ("pids", Pids);
               end;
            end if;
            Result.Set_Field ("resource_limits", Limits);
         end;
      end if;

      if Length (Item.Restart_Policy) > 0 then
         Result.Set_Field ("restart_policy", To_String (Item.Restart_Policy));
      end if;
      return Write (Result);
   end To_JSON;

   function Create (Conn : Connection; Item : Spec) return String is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.POST, "/containers/create", Content => To_JSON (Item));
   begin
      HTTP.Check (Reply);
      return JSON_Fields.Text (Parse (To_String (Reply.Data)), "Id");
   end Create;

   function Run (Conn : Connection; Item : Spec) return String is
      Id : constant String := Create (Conn, Item);
   begin
      Start (Conn, Id);
      return Id;
   end Run;

   function Demultiplex (Data : String) return String is
      Result   : Unbounded_String;
      Position : Positive := Data'First;
   begin
      while Position + 7 <= Data'Last loop
         declare
            Size : Long_Long_Integer := 0;
         begin
            for I in Position + 4 .. Position + 7 loop
               Size := Size * 256 + Long_Long_Integer (Character'Pos (Data (I)));
            end loop;
            Position := Position + 8;
            exit when Size > Long_Long_Integer (Data'Last - Position + 1);
            Append (Result, Data (Position .. Position + Natural (Size) - 1));
            Position := Position + Natural (Size);
         end;
      end loop;
      return To_String (Result);
   end Demultiplex;

   function Logs (Conn : Connection; Name : String; Tail : Natural := 0) return String is
      Item  : constant Info := Inspect (Conn, Name);
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.GET,
                      Path (Name, "/logs?stdout=true&stderr=true")
                      & (if Tail > 0 then "&" & HTTP.Parameter ("tail", Image_Of (Tail)) else ""));
   begin
      HTTP.Check (Reply);
      return (if Item.Tty then To_String (Reply.Data) else Demultiplex (To_String (Reply.Data)));
   end Logs;

   function Parse_Stats (Text : String) return Stats is
      Value   : constant JSON_Value := Parse (Text);
      Samples : constant JSON_Value := Field (Value, "Stats");
   begin
      if Samples.Kind /= JSON_Array_Type or else Length (JSON_Array'(Get (Samples))) = 0 then
         raise API_Error with "podman returned no stats";
      end if;
      declare
         Sample : constant JSON_Value := Get (JSON_Array'(Get (Samples)), 1);
      begin
         return (CPU       => Real (Sample, "CPU"),
                 Mem_Perc  => Real (Sample, "MemPerc"),
                 Mem_Usage => Number (Sample, "MemUsage"),
                 Mem_Limit => Number (Sample, "MemLimit"));
      end;
   end Parse_Stats;

   function Get_Stats (Conn : Connection; Name : String) return Stats is
      Reply : constant HTTP.Response :=
        HTTP.Request (Conn, HTTP.GET,
                      "/containers/stats?" & HTTP.Parameter ("containers", Name)
                      & "&stream=false");
   begin
      HTTP.Check (Reply);
      return Parse_Stats (To_String (Reply.Data));
   end Get_Stats;

end Podman.Containers;
