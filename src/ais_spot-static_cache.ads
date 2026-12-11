--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Opt-in static-data cache: joins type 24 part A (name) with part B
--  (callsign, ship type, dimensions/mothership) for the same MMSI.
--
--  Decoding stays stateless and independent of arrival order; callers
--  that want cross-message name resolution feed every decoded message
--  through Observe and read the merged entry back with Lookup. The
--  cache is a fixed 32-entry array (no heap), replacing entries
--  round-robin once full, so hostile input cannot grow state.

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with Ais_Spot.Decode;
use Ais_Spot.Decode;

package Ais_Spot.Static_Cache is

   Max_Entries : constant := 32;

   type Static_Info is record
      MMSI          : Unsigned_32 := 0;
      Present       : Boolean := False;
      Part_A_Seen   : Boolean := False;
      Part_B_Seen   : Boolean := False;
      Name          : Name_String := [others => ' '];
      Name_Len      : Natural range 0 .. 20 := 0;
      Callsign      : Callsign_String := [others => ' '];
      Call_Len      : Natural range 0 .. 7 := 0;
      Has_Callsign  : Boolean := False;
      Ship_Type     : Unsigned_32 := 0;
      To_Bow        : Unsigned_32 := 0;
      To_Stern      : Unsigned_32 := 0;
      To_Port       : Unsigned_32 := 0;
      To_Stbd       : Unsigned_32 := 0;
      Has_Dimensions : Boolean := False;
      Has_Mothership : Boolean := False;
      Mothership    : Unsigned_32 := 0;
   end record;

   type Entry_Array is array (Positive range 1 .. Max_Entries)
     of Static_Info;

   type Cache is record
      Count     : Natural range 0 .. Max_Entries := 0;
      Next_Slot : Positive range 1 .. Max_Entries := 1;
      Entries   : Entry_Array :=
        [others => Static_Info'(others => <>)];
   end record;

   --  Merge a decoded message into the cache. Messages other than a
   --  successfully decoded type 24 are ignored. A 24A and a 24B for the
   --  same MMSI share one entry regardless of order; a later part only
   --  updates its own fields.
   procedure Observe (C : in out Cache; Msg : Decoded_Message);

   --  Return the merged entry for MMSI, or a zeroed (Present = False)
   --  entry when the MMSI has not been seen.
   function Lookup (C : Cache; MMSI : Unsigned_32) return Static_Info;

   --  True when at least one part was observed for MMSI.
   function Known (C : Cache; MMSI : Unsigned_32) return Boolean;

end Ais_Spot.Static_Cache;
