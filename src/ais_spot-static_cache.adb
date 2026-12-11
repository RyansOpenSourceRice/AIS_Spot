--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body Ais_Spot.Static_Cache is

   procedure Observe (C : in out Cache; Msg : Decoded_Message) is
      Idx : Natural := 0;
   begin
      if Msg.Status /= None or else Msg.Kind /= 24 then
         return;
      end if;
      for I in 1 .. Max_Entries loop
         pragma Loop_Invariant (Idx = 0 or else Idx in 1 .. Max_Entries);
         if C.Entries (I).Present
           and then C.Entries (I).MMSI = Msg.MMSI
         then
            Idx := I;
            exit;
         end if;
      end loop;
      if Idx = 0 then
         if C.Count < Max_Entries then
            C.Count := C.Count + 1;
            Idx := C.Count;
         else
            Idx := C.Next_Slot;
            C.Next_Slot := (Idx mod Max_Entries) + 1;
         end if;
         C.Entries (Idx) := (others => <>);
         C.Entries (Idx).MMSI := Msg.MMSI;
         C.Entries (Idx).Present := True;
      end if;
      pragma Assert (Idx in 1 .. Max_Entries);
      if Msg.St24.Part = Part_A then
         C.Entries (Idx).Part_A_Seen := True;
         C.Entries (Idx).Name := Msg.St24.Name;
         C.Entries (Idx).Name_Len := Msg.St24.Name_Len;
      else
         C.Entries (Idx).Part_B_Seen := True;
         C.Entries (Idx).Ship_Type := Msg.St24.Ship_Type;
         C.Entries (Idx).Callsign := Msg.St24.Callsign;
         C.Entries (Idx).Call_Len := Msg.St24.Call_Len;
         C.Entries (Idx).Has_Callsign := Msg.St24.Call_Len > 0;
         C.Entries (Idx).To_Bow := Msg.St24.To_Bow;
         C.Entries (Idx).To_Stern := Msg.St24.To_Stern;
         C.Entries (Idx).To_Port := Msg.St24.To_Port;
         C.Entries (Idx).To_Stbd := Msg.St24.To_Stbd;
         C.Entries (Idx).Has_Mothership := Msg.St24.Has_Mothership;
         C.Entries (Idx).Mothership := Msg.St24.Mothership;
         C.Entries (Idx).Has_Dimensions :=
           not Msg.St24.Has_Mothership;
      end if;
   end Observe;

   function Lookup (C : Cache; MMSI : Unsigned_32) return Static_Info is
   begin
      for I in 1 .. Max_Entries loop
         if C.Entries (I).Present and then C.Entries (I).MMSI = MMSI then
            return C.Entries (I);
         end if;
      end loop;
      return (others => <>);
   end Lookup;

   function Known (C : Cache; MMSI : Unsigned_32) return Boolean is
   begin
      return Lookup (C, MMSI).Present;
   end Known;

end Ais_Spot.Static_Cache;
