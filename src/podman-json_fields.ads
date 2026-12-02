--  AI-Generated: written with Claude Code (Claude Opus 5.5)

--  Reading the replies of podman. A field which is missing or null reads as the empty or zero
--  value, as podman leaves out empty fields.

with GNATCOLL.JSON;

package Podman.JSON_Fields is

   use GNATCOLL.JSON;

   function Parse (Text : String) return JSON_Value;
   --  Raises API_Error if Text isn't valid JSON

   function Field (Value : JSON_Value; Name : String) return JSON_Value;
   --  JSON_Null if Value isn't an object or has no such field

   function Text (Value : JSON_Value) return String;
   function Text (Value : JSON_Value; Name : String) return String;

   function Number (Value : JSON_Value) return Long_Long_Integer;
   function Number (Value : JSON_Value; Name : String) return Long_Long_Integer;

   function Real (Value : JSON_Value) return Long_Float;
   function Real (Value : JSON_Value; Name : String) return Long_Float;

   function Flag (Value : JSON_Value; Name : String) return Boolean;

   function Texts (Value : JSON_Value; Name : String) return String_Vectors.Vector;
   --  An array of strings; other elements are skipped

   function To_JSON (Items : String_Vectors.Vector) return JSON_Value;
   function To_JSON (Items : String_Maps.Map) return JSON_Value;

end Podman.JSON_Fields;
