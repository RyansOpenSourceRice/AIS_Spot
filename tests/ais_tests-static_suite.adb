--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with Interfaces; use Interfaces;
with Ais_Spot; use Ais_Spot;
with Ais_Spot.Nmea; use Ais_Spot.Nmea;
with Ais_Spot.Reassemble; use Ais_Spot.Reassemble;
with Ais_Spot.Decode; use Ais_Spot.Decode;
with Ais_Spot.Static_Cache; use Ais_Spot.Static_Cache;

package body Ais_Tests.Static_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_B_Then_A (T : in out Test_Cases.Test_Case'Class);
   procedure Test_A_Then_B (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Unknown (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Ignore (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Eviction (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Static 24A/24B cache");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_B_Then_A'Access, "24B before 24A resolves name");
      Registration.Register_Routine
        (T, Test_A_Then_B'Access, "24A before 24B keeps name");
      Registration.Register_Routine
        (T, Test_Unknown'Access, "unknown MMSI is absent");
      Registration.Register_Routine
        (T, Test_Ignore'Access, "non-24 and failed messages ignored");
      Registration.Register_Routine
        (T, Test_Eviction'Access, "full cache replaces round-robin");
   end Register_Tests;

   function Decode_One (Line : String) return Decoded_Message is
      S : Sentence;
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind := Bad_Reassembly;
   begin
      Parse_Line (Line, S, Error);
      if Error /= None then
         return (Kind => 1, Status => Error, others => <>);
      end if;
      Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
      if Error /= None or else not Complete then
         return (Kind => 1, Status => Bad_Reassembly, others => <>);
      end if;
      return Parse_Message (Payload (1 .. Payload_Len), Fill);
   end Decode_One;

   procedure Check_Merged
     (Info : Static_Info; T : Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Assert (Info.Present, "entry present");
      Assert (Info.Part_A_Seen, "part A seen");
      Assert (Info.Part_B_Seen, "part B seen");
      Assert (Info.MMSI = 211_456_789, "mmsi");
      Assert (Info.Name_Len = 15, "name len");
      Assert
        (Info.Name (1 .. Info.Name_Len) = "TEST BOAT ALPHA", "name");
      Assert (Info.Has_Callsign, "has callsign");
      Assert (Info.Call_Len = 7, "call len");
      Assert
        (Info.Callsign (1 .. Info.Call_Len) = "ABC1234", "callsign");
      Assert (Info.Ship_Type = 60, "ship type");
      Assert (Info.Has_Dimensions, "has dimensions");
      Assert (Info.To_Bow = 5, "bow");
      Assert (not Info.Has_Mothership, "no mothership");
   end Check_Merged;

   procedure Test_B_Then_A (T : in out Test_Cases.Test_Case'Class) is
      C : Cache;
      B_Msg : constant Decoded_Message :=
        Decode_One
          ("!AIVDM,1,1,,A,H39bC5Dt7B=;123123ijkl0`5220,0*62");
      A_Msg : constant Decoded_Message :=
        Decode_One
          ("!AIVDM,1,1,,A,H39bC5A@E=B08t5B04i0P622220,2*49");
      Info : Static_Info;
   begin
      Assert (B_Msg.Status = None and then B_Msg.Kind = 24, "24B decodes");
      Assert (A_Msg.Status = None and then A_Msg.Kind = 24, "24A decodes");
      Observe (C, B_Msg);
      Info := Lookup (C, 211_456_789);
      Assert (Info.Present and then Info.Part_B_Seen, "B cached first");
      Assert (not Info.Part_A_Seen, "no name yet");
      Assert (Info.Name_Len = 0, "empty name before A");
      Observe (C, A_Msg);
      Info := Lookup (C, 211_456_789);
      Check_Merged (Info, T);
   end Test_B_Then_A;

   procedure Test_A_Then_B (T : in out Test_Cases.Test_Case'Class) is
      C : Cache;
      A_Msg : constant Decoded_Message :=
        Decode_One
          ("!AIVDM,1,1,,A,H39bC5A@E=B08t5B04i0P622220,2*49");
      B_Msg : constant Decoded_Message :=
        Decode_One
          ("!AIVDM,1,1,,A,H39bC5Dt7B=;123123ijkl0`5220,0*62");
      Info : Static_Info;
   begin
      Observe (C, A_Msg);
      Info := Lookup (C, 211_456_789);
      Assert (Info.Present and then Info.Part_A_Seen, "A cached first");
      Assert (not Info.Part_B_Seen, "no callsign yet");
      Observe (C, B_Msg);
      Info := Lookup (C, 211_456_789);
      Check_Merged (Info, T);
   end Test_A_Then_B;

   procedure Test_Unknown (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : Cache;
      Info : Static_Info;
   begin
      Observe (C, Decode_One
        ("!AIVDM,1,1,,A,H39bC5A@E=B08t5B04i0P622220,2*49"));
      Info := Lookup (C, 211_456_790);
      Assert (not Info.Present, "unknown absent");
      Assert (not Known (C, 211_456_790), "known false");
      Assert (Known (C, 211_456_789), "known true");
   end Test_Unknown;

   procedure Test_Ignore (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : Cache;
      P : constant Decoded_Message :=
        Decode_One ("!AIVDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*07");
      Bad : constant Decoded_Message :=
        (Kind => 24, Status => Bad_Length, MMSI => 211_456_789,
         others => <>);
   begin
      Observe (C, P);
      Observe (C, Bad);
      Assert (not Known (C, 211_456_789), "failed 24 ignored");
      Assert (C.Count = 0, "cache stays empty");
   end Test_Ignore;

   procedure Test_Eviction (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : Cache;
      Name : constant Name_String := [others => 'X'];
      Info : Static_Info;
   begin
      for I in 1 .. Max_Entries loop
         declare
            M : constant Decoded_Message :=
              (Kind => 24, Status => None, MMSI => 1_000 + Unsigned_32 (I),
               St24 => (Part => Part_A, Name => Name, Name_Len => 20,
                        others => <>),
               others => <>);
         begin
            Observe (C, M);
         end;
      end loop;
      Assert (C.Count = Max_Entries, "cache full");
      Assert (Known (C, 1_001), "first entry present");
      --  33rd distinct MMSI replaces slot 1 (round-robin).
      Observe (C,
        (Kind => 24, Status => None, MMSI => 2_000,
         St24 => (Part => Part_A, Name => Name, Name_Len => 20,
                  others => <>),
         others => <>));
      Assert (C.Count = Max_Entries, "count capped");
      Assert (not Known (C, 1_001), "oldest evicted");
      Assert (Known (C, 2_000), "newest present");
      Info := Lookup (C, 2_000);
      Assert (Info.Name_Len = 20, "newest name stored");
      Assert (Known (C, 1_002), "second entry retained");
   end Test_Eviction;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Ais_Tests.Static_Suite;
