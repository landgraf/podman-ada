--  AI-Generated: written with Claude Code (Claude Opus 5.5)

package body Podman.JSON_Fields is

   function Parse (Text : String) return JSON_Value is
      Result : constant Read_Result := Read (Text);
   begin
      if not Result.Success then
         raise API_Error with "invalid JSON from podman: " & Format_Parsing_Error (Result.Error);
      end if;
      return Result.Value;
   end Parse;

   function Field (Value : JSON_Value; Name : String) return JSON_Value is
     (if Value.Kind = JSON_Object_Type and then Value.Has_Field (Name)
      then Value.Get (Name)
      else JSON_Null);

   function Text (Value : JSON_Value) return String is
     (if Value.Kind = JSON_String_Type then Get (Value) else "");

   function Text (Value : JSON_Value; Name : String) return String is
     (Text (Field (Value, Name)));

   function Number (Value : JSON_Value) return Long_Long_Integer is
   begin
      case Value.Kind is
         when JSON_Int_Type =>
            return Get (Value);
         when JSON_Float_Type =>
            return Long_Long_Integer (Long_Float'Truncation (Get_Long_Float (Value)));
         when others =>
            return 0;
      end case;
   end Number;

   function Number (Value : JSON_Value; Name : String) return Long_Long_Integer is
     (Number (Field (Value, Name)));

   function Real (Value : JSON_Value) return Long_Float is
   begin
      case Value.Kind is
         when JSON_Int_Type =>
            return Long_Float (Long_Long_Integer'(Get (Value)));
         when JSON_Float_Type =>
            return Get_Long_Float (Value);
         when others =>
            return 0.0;
      end case;
   end Real;

   function Real (Value : JSON_Value; Name : String) return Long_Float is
     (Real (Field (Value, Name)));

   function Flag (Value : JSON_Value; Name : String) return Boolean is
      Item : constant JSON_Value := Field (Value, Name);
   begin
      return Item.Kind = JSON_Boolean_Type and then Get (Item);
   end Flag;

   function Texts (Value : JSON_Value; Name : String) return String_Vectors.Vector is
      Item   : constant JSON_Value := Field (Value, Name);
      Result : String_Vectors.Vector;
   begin
      if Item.Kind = JSON_Array_Type then
         declare
            Items : constant JSON_Array := Get (Item);
         begin
            for Index in 1 .. Length (Items) loop
               if Get (Items, Index).Kind = JSON_String_Type then
                  Result.Append (String'(Get (Get (Items, Index))));
               end if;
            end loop;
         end;
      end if;
      return Result;
   end Texts;

   function To_JSON (Items : String_Vectors.Vector) return JSON_Value is
      Result : JSON_Array;
   begin
      for Item of Items loop
         Append (Result, Create (Item));
      end loop;
      return Create (Result);
   end To_JSON;

   function To_JSON (Items : String_Maps.Map) return JSON_Value is
      Result : constant JSON_Value := Create_Object;
   begin
      for Position in Items.Iterate loop
         Result.Set_Field (String_Maps.Key (Position), String_Maps.Element (Position));
      end loop;
      return Result;
   end To_JSON;

end Podman.JSON_Fields;
