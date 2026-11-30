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

package body Ais_Tests.Decode_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Decode_Lines
     (L1, L2 : String; Two : Boolean;
      Msg    : in out Decoded_Message; Error : out Error_Kind);

   procedure Test_T01 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T03 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T04 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T05 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T06 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T07 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T08 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T09 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T10 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T11 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T12 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T13 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T14 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T15 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T15b (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T16 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T17 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T18 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T19 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T20 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T21 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T22_Area (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T22_Addr (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T23 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T24A (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T24B (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T25 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T26 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_T27 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Short_Frame (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Truncated (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Bad_Char (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Helpers (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Struct6 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Struct8 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Unknown (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Decode 1..27");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine (T, Test_T01'Access, "type 1");
      Registration.Register_Routine (T, Test_T03'Access, "type 3");
      Registration.Register_Routine (T, Test_T04'Access, "type 4");
      Registration.Register_Routine (T, Test_T05'Access, "type 5 two-part");
      Registration.Register_Routine (T, Test_T06'Access, "type 6");
      Registration.Register_Routine (T, Test_T07'Access, "type 7");
      Registration.Register_Routine (T, Test_T08'Access, "type 8");
      Registration.Register_Routine (T, Test_T09'Access, "type 9");
      Registration.Register_Routine (T, Test_T10'Access, "type 10");
      Registration.Register_Routine (T, Test_T11'Access, "type 11");
      Registration.Register_Routine (T, Test_T12'Access, "type 12");
      Registration.Register_Routine (T, Test_T13'Access, "type 13");
      Registration.Register_Routine (T, Test_T14'Access, "type 14");
      Registration.Register_Routine (T, Test_T15'Access, "type 15");
      Registration.Register_Routine
        (T, Test_T15b'Access, "type 15 two-type 112-bit");
      Registration.Register_Routine (T, Test_T16'Access, "type 16");
      Registration.Register_Routine (T, Test_T17'Access, "type 17");
      Registration.Register_Routine (T, Test_T18'Access, "type 18");
      Registration.Register_Routine (T, Test_T19'Access, "type 19");
      Registration.Register_Routine (T, Test_T20'Access, "type 20");
      Registration.Register_Routine (T, Test_T21'Access, "type 21");
      Registration.Register_Routine (T, Test_T22_Area'Access, "type 22 area");
      Registration.Register_Routine
        (T, Test_T22_Addr'Access, "type 22 addressed");
      Registration.Register_Routine (T, Test_T23'Access, "type 23");
      Registration.Register_Routine (T, Test_T24A'Access, "type 24A");
      Registration.Register_Routine (T, Test_T24B'Access, "type 24B");
      Registration.Register_Routine (T, Test_T25'Access, "type 25");
      Registration.Register_Routine (T, Test_T26'Access, "type 26");
      Registration.Register_Routine (T, Test_T27'Access, "type 27");
      Registration.Register_Routine
        (T, Test_Short_Frame'Access, "short frame rejected");
      Registration.Register_Routine
        (T, Test_Truncated'Access, "sub-header frame truncated");
      Registration.Register_Routine
        (T, Test_Bad_Char'Access, "bad armor char rejected");
      Registration.Register_Routine
        (T, Test_Helpers'Access, "degree helpers and aux check");
      Registration.Register_Routine
        (T, Test_Struct6'Access, "structured type 6 goldens");
      Registration.Register_Routine
        (T, Test_Struct8'Access, "structured type 8 goldens");
      Registration.Register_Routine
        (T, Test_Unknown'Access, "unknown DAC/FID stays envelope-only");
   end Register_Tests;

   procedure Decode_Lines
     (L1, L2 : String; Two : Boolean;
      Msg    : in out Decoded_Message; Error : out Error_Kind)
   is
      S : Sentence;
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
   begin
      Error := Bad_Reassembly;
      Parse_Line (L1, S, Error);
      if Error /= None then
         return;
      end if;
      Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
      if Error /= None then
         return;
      end if;
      if Two then
         if Complete then
            Error := Bad_Reassembly;
            return;
         end if;
         Parse_Line (L2, S, Error);
         if Error /= None then
            return;
         end if;
         Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
         if Error /= None then
            return;
         end if;
      end if;
      if not Complete then
         Error := Bad_Reassembly;
         return;
      end if;
      Msg := Parse_Message (Payload (1 .. Payload_Len), Fill);
      Error := Msg.Status;
   end Decode_Lines;

   procedure Decode_Lines3
     (L1, L2, L3 : String;
      Msg        : in out Decoded_Message; Error : out Error_Kind)
   is
      S : Sentence;
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
   begin
      Error := Bad_Reassembly;
      Parse_Line (L1, S, Error);
      if Error /= None then
         return;
      end if;
      Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
      if Error /= None then
         return;
      end if;
      if Complete then
         Error := Bad_Reassembly;
         return;
      end if;
      Parse_Line (L2, S, Error);
      if Error /= None then
         return;
      end if;
      Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
      if Error /= None then
         return;
      end if;
      if Complete then
         Error := Bad_Reassembly;
         return;
      end if;
      Parse_Line (L3, S, Error);
      if Error /= None then
         return;
      end if;
      Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
      if Error /= None then
         return;
      end if;
      if not Complete then
         Error := Bad_Reassembly;
         return;
      end if;
      Msg := Parse_Message (Payload (1 .. Payload_Len), Fill);
      Error := Msg.Status;
   end Decode_Lines3;

   procedure Check_Ok
     (Line : String; Msg : out Decoded_Message; Kind : Msg_Id_Type;
      T    : Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Error : Error_Kind;
   begin
      Decode_Lines (Line, "", False, Msg, Error);
      Assert (Error = None, "decode ok: " & Line);
      Assert (Msg.Kind = Kind, "message kind");
   end Check_Ok;

   procedure Test_T01 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*07", Msg, 1, T);
      Assert (Msg.MMSI = 201_002_345, "mmsi");
      Assert (Msg.Pos.Speed = 87, "sog");
      Assert (Msg.Pos.Accuracy, "accuracy");
      Assert (Msg.Pos.Lon = -73_467_720, "lon");
      Assert (Msg.Pos.Lat = 22_692_780, "lat");
      Assert (Msg.Pos.Course = 2_215, "cog");
      Assert (Msg.Pos.Heading = 221, "hdg");
      Assert (Msg.Pos.Radio_Valid, "radio valid");
   end Test_T01;

   procedure Test_T03 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,32wd=JP01ToAQl0E:vh3Q2lD0000,0*7C", Msg, 3, T);
      Assert (Msg.MMSI = 201_002_346, "mmsi");
      Assert (Msg.Pos.Speed = 100, "sog");
      Assert (Msg.Pos.Lon = -73_200_000, "lon");
      Assert (Msg.Pos.Lat = 22_200_000, "lat");
   end Test_T03;

   procedure Test_T04 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,468rVoivbvd00o?O5hEa3c100000,0*0F", Msg, 4, T);
      Assert (Msg.Rep.Year = 2_026, "year");
      Assert (Msg.Rep.Month = 11, "month");
      Assert (Msg.Rep.Day = 29, "day");
      Assert (Msg.Rep.Hour = 12, "hour");
      Assert (Msg.Rep.Lon = -73_467_720, "lon");
      Assert (Msg.Rep.Radio = 0, "radio");
   end Test_T04;

   procedure Test_T05 (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Msg : Decoded_Message;
      Error : Error_Kind;
   begin
      Decode_Lines
        ("!AIVDM,2,1,1,A,52wd=J@0Bm`ML@77;?@EP4m0hF1HE=<Dj37;?CE6,0*3C",
         "!AIVDM,2,2,1,A,1PR576v`?F4kkAEj1DQH4ShA4p88880,2*71",
         True, Msg, Error);
      Assert (Error = None, "voyage decodes");
      Assert (Msg.Kind = 5, "kind 5");
      Assert (Msg.MMSI = 201_002_345, "mmsi");
      Assert (Msg.Voy.Imo = 1_234_567, "imo");
      Assert (Msg.Voy.Call_Len = 7, "callsign len");
      Assert
        (Msg.Voy.Callsign (1 .. Msg.Voy.Call_Len) = "WDA1234", "callsign");
      Assert (Msg.Voy.Name_Len = 20, "name len");
      Assert
        (Msg.Voy.Name (1 .. Msg.Voy.Name_Len) = "EXAMPLE VESSEL 12345",
         "name");
      Assert (Msg.Voy.Ship_Type = 70, "ship type");
      Assert (Msg.Voy.To_Bow = 12, "bow");
      Assert (Msg.Voy.Draught = 88, "draught");
      Assert (Msg.Voy.Dest_Len = 15, "dest len");
      Assert
        (Msg.Voy.Dest (1 .. Msg.Voy.Dest_Len) = "SOMEWHERE ROADS", "dest");
      Assert (Msg.Voy.DTE_Valid and not Msg.Voy.DTE, "dte");
   end Test_T05;

   procedure Test_T06 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,668rVopjJTiD04dPDhht,2*7E", Msg, 6, T);
      Assert (Msg.B6.Seqno = 2, "seqno");
      Assert (Msg.B6.Dest = 211_456_789, "dest");
      Assert (Msg.B6.Dac = 1, "dac");
      Assert (Msg.B6.Fid = 11, "fid");
      Assert (Msg.B6.Data_Bits = 30, "data bits");
      Assert (Msg.B6.Data (1) = 16#20#, "data byte 1");
      Assert (Msg.B6.Data (2) = 16#53#, "data byte 2");
      Assert (Msg.B6.Data (3) = 16#0C#, "data byte 3");
      Assert (Msg.B6.Data (4) = 16#3C#, "data byte 4");
   end Test_T06;

   procedure Test_T07 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,768rVohgs3FT,0*09", Msg, 7, T);
      Assert (Msg.Ack.Count = 1, "count");
      Assert (Msg.Ack.MMSI (1) = 201_002_345, "mmsi1");
      Assert (Msg.Ack.Seqno (1) = 0, "seqno1");
   end Test_T07;

   procedure Test_T08 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,868rVoh0Grg0,4*65", Msg, 8, T);
      Assert (Msg.B8.Dac = 1, "dac");
      Assert (Msg.B8.Fid = 31, "fid");
      Assert (Msg.B8.Data_Bits = 12, "data bits");
      Assert (Msg.B8.Data (1) = 16#AB#, "data byte 1");
      Assert (Msg.B8.Data (2) = 16#C0#, "data byte 2");
   end Test_T08;

   procedure Test_T09 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,91b4N?Au1pP;LK0LW3P:S;@08000,0*72", Msg, 9, T);
      Assert (Msg.Sar.Alt = 500, "alt");
      Assert (Msg.Sar.Speed = 120, "speed");
      Assert (Msg.Sar.Lon = 1_500_000, "lon");
      Assert (Msg.Sar.Lat = 30_000_000, "lat");
      Assert (Msg.Sar.Course = 2_700, "course");
      Assert (Msg.Sar.Second = 45, "second");
      Assert (Msg.Sar.Assigned, "assigned");
      Assert (Msg.Sar.Radio = 0, "radio");
   end Test_T09;

   procedure Test_T10 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,:68rVoiR>af0,0*6B", Msg, 10, T);
      Assert (Msg.Iq.Dest = 412_002_016, "dest");
   end Test_T10;

   procedure Test_T11 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,;68rVpAvbvdN?o?O5hEa3c100000,0*46", Msg, 11, T);
      Assert (Msg.MMSI = 412_002_017, "mmsi");
      Assert (Msg.Rep.Minute = 30, "minute");
      Assert (Msg.Rep.Second = 15, "second");
   end Test_T11;

   procedure Test_T12 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,<68rVoljJTiD31<<P8?=5,0*37", Msg, 12, T);
      Assert (Msg.S12.Seqno = 1, "seqno");
      Assert (Msg.S12.Dest = 211_456_789, "dest");
      Assert (Msg.S12.Text_Len = 9, "text len");
      Assert
        (Msg.S12.Text (1 .. Msg.S12.Text_Len) = "CALL HOME", "text");
   end Test_T12;

   procedure Test_T13 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,=68rVohgs3FU<Va<EP,4*24", Msg, 13, T);
      Assert (Msg.Ack.Count = 2, "count");
      Assert (Msg.Ack.MMSI (1) = 201_002_345, "mmsi1");
      Assert (Msg.Ack.Seqno (1) = 1, "seqno1");
      Assert (Msg.Ack.MMSI (2) = 211_456_789, "mmsi2");
      Assert (Msg.Ack.Seqno (2) = 2, "seqno2");
   end Test_T13;

   procedure Test_T14 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,>68rVohT<D8E8N04PD4@,2*74", Msg, 14, T);
      Assert (Msg.S14.Text_Len = 13, "text len");
      Assert
        (Msg.S14.Text (1 .. Msg.S14.Text_Len) = "ICEBERG AHEAD", "text");
   end Test_T14;

   procedure Test_T15 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,?68rVohgs3FT<O@,2*30", Msg, 15, T);
      Assert (Msg.Iq15.Mmsi_1 = 201_002_345, "mmsi1");
      Assert (Msg.Iq15.Type_1_1 = 3, "type");
      Assert (Msg.Iq15.Offset_1_1 = 500, "offset");
      Assert (not Msg.Iq15.Has_1_2, "no second pair");
      Assert (not Msg.Iq15.Has_2, "no station 2");
   end Test_T15;

   procedure Test_T15b (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,?68rVohgs3FT<O@5:t0,2*7B", Msg, 15, T);
      Assert (Msg.Iq15.Mmsi_1 = 201_002_345, "mmsi1");
      Assert (Msg.Iq15.Has_1_2, "second pair");
      Assert (Msg.Iq15.Type_1_2 = 5, "type2");
      Assert (Msg.Iq15.Offset_1_2 = 700, "offset2");
      Assert (not Msg.Iq15.Has_2, "no station 2");
   end Test_T15b;

   procedure Test_T16 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,@68rVohgs3FTvP?0,0*57", Msg, 16, T);
      Assert (Msg.Am16.Mmsi_1 = 201_002_345, "mmsi1");
      Assert (Msg.Am16.Offset_1 = 1_000, "offset");
      Assert (Msg.Am16.Incr_1 = 60, "incr");
      Assert (not Msg.Am16.Has_Second, "single");
   end Test_T16;

   procedure Test_T17 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,A68rVohrV0rV0:d,2*16", Msg, 17, T);
      Assert (Msg.Dg17.Lon = 60_000, "lon");
      Assert (Msg.Dg17.Lat = 30_000, "lat");
      Assert (Msg.Dg17.Data_Bits = 8, "data bits");
      Assert (Msg.Dg17.Data (1) = 16#AB#, "data byte");
   end Test_T17;

   procedure Test_T18 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,B,B39bC5@0=p:L=t7iDeQBSwuUh000,0*4B", Msg, 18, T);
      Assert (Msg.MMSI = 211_456_789, "mmsi");
      Assert (Msg.B18.Speed = 55, "speed");
      Assert (Msg.B18.Lon = 5_474_040, "lon");
      Assert (Msg.B18.Lat = 32_592_600, "lat");
      Assert (Msg.B18.Course = 1_320, "course");
      Assert (Msg.B18.Heading = 511, "heading n/a");
      Assert (Msg.B18.CS, "cs unit");
      Assert (not Msg.B18.Assigned, "not assigned");
      Assert (Msg.B18.Radio = 0, "radio");
   end Test_T18;

   procedure Test_T19 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,B,C39bC5@0=p:L=t7iDeQBPeMP`:Va04N2a02HP@311110N0D2Q12P,0*19",
         Msg, 19, T);
      Assert (Msg.B19.Name_Len = 15, "name len");
      Assert
        (Msg.B19.Name (1 .. Msg.B19.Name_Len) = "TEST BOAT ALPHA", "name");
      Assert (Msg.B19.Ship_Type = 60, "ship type");
      Assert (Msg.B19.DTE, "dte");
      Assert (not Msg.B19.Assigned, "not assigned");
   end Test_T19;

   procedure Test_T20 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,D68rVoh6@l6@,0*23", Msg, 20, T);
      Assert (Msg.Lm20.Count = 1, "count");
      Assert (Msg.Lm20.Stations (1).Offset = 100, "offset");
      Assert (Msg.Lm20.Stations (1).Number = 3, "number");
      Assert (Msg.Lm20.Stations (1).Timeout = 2, "timeout");
      Assert (Msg.Lm20.Stations (1).Increment = 100, "increment");
   end Test_T20;

   procedure Test_T21 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,E>j9bMRQ:Wdh0ph@@@@@@@@@@@@@EgVP?Li@020@88g010,4*75",
         Msg, 21, T);
      Assert (Msg.At21.Aid_Type = 5, "aid type");
      Assert (Msg.At21.Name_Len = 7, "name len");
      Assert
        (Msg.At21.Name (1 .. Msg.At21.Name_Len) = "BUOY A1", "name");
      Assert (Msg.At21.Lon = 5_700_000, "lon");
      Assert (Msg.At21.Lat = 32_400_000, "lat");
      Assert (Msg.At21.Virtual, "virtual");
      Assert (not Msg.At21.Assigned, "not assigned");
   end Test_T21;

   procedure Test_T22_Area (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,F68rVoj2N2P@:S1vT0Bh3pL1P000,0*2F", Msg, 22, T);
      Assert (Msg.Ch22.Chan_A = 2_087, "chan a");
      Assert (Msg.Ch22.Chan_B = 2_088, "chan b");
      Assert (not Msg.Ch22.Addressed, "broadcast");
      Assert (Msg.Ch22.Ne_Lon = 5_400, "ne lon");
      Assert (Msg.Ch22.Sw_Lat = 31_800, "sw lat");
      Assert (Msg.Ch22.Zone_Size = 3, "zone");
   end Test_T22_Area;

   procedure Test_T22_Addr (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,F68rVoj2N2PAOn6e839bC5@A0000,0*45", Msg, 22, T);
      Assert (Msg.Ch22.Addressed, "addressed");
      Assert (Msg.Ch22.Dest_1 = 201_002_345, "dest1");
      Assert (Msg.Ch22.Dest_2 = 211_456_789, "dest2");
      Assert (Msg.Ch22.Zone_Size = 2, "zone");
   end Test_T22_Addr;

   procedure Test_T23 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,G68rVoh5APwB09H1t>1AP000F80,2*3B", Msg, 23, T);
      Assert (Msg.Gr23.Ne_Lon = 5_400, "ne lon");
      Assert (Msg.Gr23.Station_Type = 1, "station");
      Assert (Msg.Gr23.Ship_Type = 70, "ship");
      Assert (Msg.Gr23.TxRx = 1, "txrx");
      Assert (Msg.Gr23.Interval = 6, "interval");
      Assert (Msg.Gr23.Quiet = 2, "quiet");
   end Test_T23;

   procedure Test_T24A (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,H39bC5A@E=B08t5B04i0P622220,2*49", Msg, 24, T);
      Assert (Msg.St24.Part = Part_A, "part a");
      Assert (Msg.St24.Name_Len = 15, "name len");
      Assert
        (Msg.St24.Name (1 .. Msg.St24.Name_Len) = "TEST BOAT ALPHA", "name");
   end Test_T24A;

   procedure Test_T24B (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,H39bC5Dt7B=;123123ijkl0`5220,0*62", Msg, 24, T);
      Assert (Msg.St24.Part = Part_B, "part b");
      Assert (Msg.St24.Ship_Type = 60, "ship type");
      Assert (Msg.St24.Vendor_Len = 7, "vendor len");
      Assert
        (Msg.St24.Vendor (1 .. Msg.St24.Vendor_Len) = "GRMKABC", "vendor");
      Assert (Msg.St24.Model = 2, "model");
      Assert (Msg.St24.Serial = 790_659, "serial");
      Assert (Msg.St24.Call_Len = 7, "call len");
      Assert
        (Msg.St24.Callsign (1 .. Msg.St24.Call_Len) = "ABC1234", "callsign");
      Assert (Msg.St24.To_Bow = 5, "bow");
      Assert (not Msg.St24.Has_Mothership, "no mothership");
   end Test_T24B;

   procedure Test_T25 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,I68rVotgs3FT1=;:,0*66", Msg, 25, T);
      Assert (Msg.S25.Addressed, "addressed");
      Assert (Msg.S25.Structured, "structured");
      Assert (Msg.S25.Dest = 201_002_345, "dest");
      Assert (Msg.S25.App_Id = 1_234, "app id");
      Assert (Msg.S25.Data_Bits = 8, "data bits");
      Assert (Msg.S25.Data (1) = 16#CA#, "data byte");
   end Test_T25;

   procedure Test_T26 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDM,1,1,,A,J68rVojckNt005,0*44", Msg, 26, T);
      Assert (not Msg.S26.Addressed, "broadcast");
      Assert (not Msg.S26.Structured, "unstructured");
      Assert (Msg.S26.Data_Bits = 24, "data bits");
      Assert (Msg.S26.Data (1) = 16#AB#, "data byte 1");
      Assert (Msg.S26.Data (2) = 16#CD#, "data byte 2");
      Assert (Msg.S26.Data (3) = 16#EF#, "data byte 3");
      Assert (Msg.S26.Radio = 5, "radio");
   end Test_T26;

   procedure Test_T27 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      Check_Ok
        ("!AIVDO,1,1,,A,K8VSqb8Ph>@m2njj,0*0E", Msg, 27, T);
      Assert (Msg.Lr27.Accuracy, "accuracy");
      Assert (not Msg.Lr27.Raim, "no raim");
      Assert (Msg.Lr27.Status = 2, "status");
      Assert (Msg.Lr27.Lon = 12_345, "lon");
      Assert (Msg.Lr27.Lat = 6_789, "lat");
      Assert (Msg.Lr27.Speed = 45, "speed");
      Assert (Msg.Lr27.Course = 300, "course");
      Assert (Msg.Lr27.Gnss, "gnss");
   end Test_T27;

   procedure Test_Short_Frame (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Msg : Decoded_Message;
      Error : Error_Kind;
   begin
      Decode_Lines
        ("!AIVDM,1,1,,A,13HOI:0P,0*30", "", False, Msg, Error);
      Assert (Error = Bad_Length, "48-bit type 1 rejected");
   end Test_Short_Frame;

   procedure Test_Truncated (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Msg : Decoded_Message;
      Error : Error_Kind;
   begin
      Decode_Lines
        ("!AIVDM,1,1,,A,13HOI:,0*50", "", False, Msg, Error);
      Assert (Error = Truncated, "36-bit frame truncated");
   end Test_Truncated;

   procedure Test_Bad_Char (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Msg : Decoded_Message;
      Error : Error_Kind;
   begin
      Decode_Lines
        ("!AIVDM,1,1,,A,12 d=J@01Go?O5hEa3c8ans20000,0*50", "", False, Msg,
         Error);
      Assert (Error = Bad_Char, "space in armor rejected");
   end Test_Bad_Char;

   procedure Test_Helpers (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (abs (Lon_To_Degrees (-73_467_720) - (-122.4462)) < 0.001,
         "lon degrees");
      Assert
        (abs (Lat_To_Degrees (22_692_780) - 37.8213) < 0.001, "lat degrees");
      Assert (Is_Auxiliary (98_123_456), "aux craft detected");
      Assert (not Is_Auxiliary (201_002_345), "normal mmsi not aux");
   end Test_Helpers;

   procedure Test_Struct6 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      --  DAC 1 FI 12 DCI short form (144 bits, no next-port/cargo).
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn40000004i8u@01WbN0,0*32", Msg, 6, T);
      Assert (Msg.MMSI = 366_999_000, "s6 mmsi");
      Assert (Msg.B6.Seqno = 1, "s6 seqno (generator default)");
      Assert (Msg.B6.Dest = 0, "s6 dest (generator default)");
      Assert (Msg.B6.Dac = 1, "dci dac");
      Assert (Msg.B6.Fid = 12, "dci fid");
      Assert (Msg.B6.Structured, "dci structured");
      Assert (Msg.B6.Detail.Kind = Sub6_Dci, "dci kind");
      Assert
        (Msg.B6.Detail.Dci.Last_Port
           (1 .. Msg.B6.Detail.Dci.Last_Port_Len) = "ROT",
         "dci last port");
      Assert (Msg.B6.Detail.Dci.L_Month = 6, "dci l month");
      Assert (Msg.B6.Detail.Dci.L_Day = 15, "dci l day");
      Assert (Msg.B6.Detail.Dci.L_Hour = 10, "dci l hour");
      Assert (Msg.B6.Detail.Dci.L_Minute = 30, "dci l minute");
      Assert (Msg.B6.Detail.Dci.Next_Port_Len = 0, "dci no next port");
      Assert (Msg.B6.Detail.Dci.Dangerous_Len = 0, "dci no cargo");
      Assert (Msg.B6.Detail.Dci.Un_Id = 0, "dci un id");

      --  DAC 1 FI 12 DCI long form (360 bits, next port + cargo).
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn40000004i8u@01WbN81=00J201iCQDPC80hDQkp=L<<502CA<BFKr8,0*70",
         Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Dci, "dci360 kind");
      Assert
        (Msg.B6.Detail.Dci.Next_Port
           (1 .. Msg.B6.Detail.Dci.Next_Port_Len) = "HAM",
         "dci next port");
      Assert (Msg.B6.Detail.Dci.N_Day = 16, "dci n day");
      Assert (Msg.B6.Detail.Dci.N_Hour = 8, "dci n hour");
      Assert
        (Msg.B6.Detail.Dci.Dangerous
           (1 .. Msg.B6.Detail.Dci.Dangerous_Len) = "GENERAL CARGO 5000T",
         "dci cargo");
      Assert
        (Msg.B6.Detail.Dci.Imd (1 .. Msg.B6.Detail.Dci.Imd_Len) = "IMD1",
         "dci imd");
      Assert (Msg.B6.Detail.Dci.Un_Id = 1_203, "dci un 1203");
      Assert (Msg.B6.Detail.Dci.Amount = 500, "dci amount");
      Assert (Msg.B6.Detail.Dci.Unit = 1, "dci unit");

      --  DAC 1 FI 16 persons short (104) and long (289) forms.
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn400000050VT0,4*1B", Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Persons, "p16 kind");
      Assert (Msg.B6.Detail.Persons.Persons = 1_234, "persons 1234");
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn400000050VT00000000000000000000000000000000,5*2A",
         Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Persons, "p16 long kind");
      Assert (Msg.B6.Detail.Persons.Persons = 1_234, "persons long 1234");

      --  DAC 1 FI 18 clearance.
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn4000000581nNaq8uA@E8@4n10ThuB1=@00P4o3423mPGhPP0000000,0*66",
         Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Clearance, "clr kind");
      Assert (Msg.B6.Detail.Clear.Linkage = 7, "clr linkage");
      Assert (Msg.B6.Detail.Clear.Day = 15, "clr day");
      Assert
        (Msg.B6.Detail.Clear.Portname
           (1 .. Msg.B6.Detail.Clear.Port_Len) = "ROTTERDAM PILOT ST",
         "clr port");
      Assert
        (Msg.B6.Detail.Clear.Dest (1 .. Msg.B6.Detail.Clear.Dest_Len) =
           "HAM01",
         "clr dest");
      Assert (Msg.B6.Detail.Clear.Lon = 270_000, "clr lon");
      Assert (Msg.B6.Detail.Clear.Lat = 3_114_000, "clr lat");

      --  DAC 1 FI 20 berthing.
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn40000005@2IHt=WbejJBCS3jBJ4:T`A1b000000000000011rh;p@@,0*1D",
         Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Berthing, "berth kind");
      Assert (Msg.B6.Detail.Berth.Linkage = 9, "berth linkage");
      Assert (Msg.B6.Detail.Berth.Berth_Length = 300, "berth length");
      Assert (Msg.B6.Detail.Berth.Berth_Depth = 120, "berth depth");
      Assert (Msg.B6.Detail.Berth.Available, "berth available");
      Assert
        (Msg.B6.Detail.Berth.Services (Agent) = 2, "berth agent svc");
      Assert (Msg.B6.Detail.Berth.Services (Tugs) = 1, "berth tugs svc");
      Assert
        (Msg.B6.Detail.Berth.Services (Ballast) = 0, "berth ballast svc");
      Assert
        (Msg.B6.Detail.Berth.Berth_Name
           (1 .. Msg.B6.Detail.Berth.Berth_Len) = "BERTH 5",
         "berth name");
      Assert (Msg.B6.Detail.Berth.Berth_Lon = 270_000, "berth lon");
      Assert (Msg.B6.Detail.Berth.Berth_Lat = 3_114_000, "berth lat");

      --  DAC 200 FI 21 ETA and FI 22 RTA.
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn400000<QD@DP4l=C445C84777;?CEWbN@j00,4*59",
         Msg, 6, T);
      Assert (Msg.B6.Dac = 200, "eta dac");
      Assert (Msg.B6.Detail.Kind = Sub6_Eta, "eta kind");
      Assert
        (Msg.B6.Detail.Eta.Country (1 .. Msg.B6.Detail.Eta.Country_Len) =
           "DE",
         "eta country");
      Assert
        (Msg.B6.Detail.Eta.Locode (1 .. Msg.B6.Detail.Eta.Locode_Len) =
           "HAM",
         "eta locode");
      Assert (Msg.B6.Detail.Eta.Tugs = 2, "eta tugs");
      Assert (Msg.B6.Detail.Eta.Airdraught = 400, "eta airdraught");
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn400000<QH@DP4l=C445C84777;?CEWbNP,2*29",
         Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Rta, "rta kind");
      Assert (Msg.B6.Detail.Rta.Status = 2, "rta status");

      --  DAC 200 FI 55 persons.
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn400000<SLI;f1P00000000,0*4E", Msg, 6, T);
      Assert (Msg.B6.Detail.Kind = Sub6_Persons200, "p200 kind");
      Assert (Msg.B6.Detail.P200.Crew = 25, "crew");
      Assert (Msg.B6.Detail.P200.Passengers = 1_500, "passengers");
      Assert (Msg.B6.Detail.P200.Personnel = 12, "personnel");

      --  DAC 235 FI 10 AtoN monitoring.
      Check_Ok
        ("!AIVDM,1,1,,A,65Mwmn400000>db04081UE0,2*3F", Msg, 6, T);
      Assert (Msg.B6.Dac = 235, "aton dac");
      Assert (Msg.B6.Detail.Kind = Sub6_Aton, "aton kind");
      Assert (Msg.B6.Detail.Aton.Ana_Int = 512, "aton ana int");
      Assert (Msg.B6.Detail.Aton.Ana_Ext1 = 256, "aton ana ext1");
      Assert (Msg.B6.Detail.Aton.Ana_Ext2 = 128, "aton ana ext2");
      Assert (Msg.B6.Detail.Aton.Racon = 1, "aton racon");
      Assert (not Msg.B6.Detail.Aton.Alarm, "aton no alarm");
      Assert (Msg.B6.Detail.Aton.Stat_Ext = 170, "aton stat ext");
      Assert (Msg.B6.Detail.Aton.Off_Pos, "aton off pos");
   end Test_Struct6;

   procedure Test_Struct8 (T : in out Test_Cases.Test_Case'Class) is
      Msg : Decoded_Message;
   begin
      --  DAC 1 FI 11 met/hydro (lat-first layout).
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn00Bj9E4<Op@3n?I7T>S388<W=EI1TRQJ3k9p:=m1TJ72Q4HDfCE00,2*0B",
         Msg, 8, T);
      Assert (Msg.MMSI = 366_999_000, "s8 mmsi");
      Assert (Msg.B8.Dac = 1, "met dac");
      Assert (Msg.B8.Fid = 11, "met fid");
      Assert (Msg.B8.Structured, "met structured");
      Assert (Msg.B8.Detail.Kind = Sub8_Met, "met kind");
      Assert (Msg.B8.Detail.Met.Lat = 2_250_000, "met lat");
      Assert (Msg.B8.Detail.Met.Lon = -7_344_000, "met lon");
      Assert (Msg.B8.Detail.Met.Wind_Speed = 100, "met wind");
      Assert (Msg.B8.Detail.Met.Wind_Gust = 60, "met gust");
      Assert (Msg.B8.Detail.Met.Air_Temp = 800, "met air temp");
      Assert (Msg.B8.Detail.Met.Pressure = 213, "met pressure");
      Assert (Msg.B8.Detail.Met.Visibility = 100, "met vis");
      Assert (Msg.B8.Detail.Met.Water_Level = 50, "met water level");
      Assert (Msg.B8.Detail.Met.C_Depth_2 = 30, "met c depth 2");
      Assert (Msg.B8.Detail.Met.Wave_Height = 25, "met wave height");
      Assert (Msg.B8.Detail.Met.Swell_Dir = 280, "met swell dir");
      Assert (Msg.B8.Detail.Met.Water_Temp = 185, "met water temp");
      Assert (Msg.B8.Detail.Met.Salinity = 340, "met salinity");

      --  DAC 1 FI 19 station signal.
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn00Dh3C97>1<PCD1D9?>P1<@810PuH5t889m?<00000000000000000,0*06",
         Msg, 8, T);
      Assert (Msg.B8.Detail.Kind = Sub8_Signal, "sig kind");
      Assert (Msg.B8.Detail.Sig.Linkage = 3, "sig linkage");
      Assert
        (Msg.B8.Detail.Sig.Station (1 .. Msg.B8.Detail.Sig.Station_Len) =
           "SIGNAL STATION ALPHA",
         "sig station");
      Assert (Msg.B8.Detail.Sig.Lon = 270_000, "sig lon");
      Assert (Msg.B8.Detail.Sig.Lat = 3_114_000, "sig lat");
      Assert (Msg.B8.Detail.Sig.Signal = 7, "sig signal");
      Assert (Msg.B8.Detail.Sig.Nextsignal = 12, "sig next");

      --  DAC 1 FI 31 met (lon-first layout, signed temps, accuracy).
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn00GtOp@14bR5s7dSj7API44UVbtPvR:5`?<WP`oD6A`L:4AQBq=D0000,4*62",
         Msg, 8, T);
      Assert (Msg.B8.Detail.Kind = Sub8_Met31, "met31 kind");
      Assert (Msg.B8.Detail.Met31.Lon = -7_344_000, "met31 lon");
      Assert (Msg.B8.Detail.Met31.Lat = 2_250_000, "met31 lat");
      Assert (Msg.B8.Detail.Met31.Accuracy, "met31 accuracy");
      Assert (Msg.B8.Detail.Met31.Air_Temp = 200, "met31 air temp");
      Assert (Msg.B8.Detail.Met31.Dew_Point = 150, "met31 dew point");
      Assert (Msg.B8.Detail.Met31.Vis_Greater, "met31 vis greater");
      Assert (Msg.B8.Detail.Met31.Water_Level = 500, "met31 water level");
      Assert (Msg.B8.Detail.Met31.Water_Temp = 185, "met31 water temp");

      --  DAC 200 FI 23 EMMA warning.
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn0j5ibw3EvDth00@Nd0GhPP08Rp0;rdPDjC:L0,2*62",
         Msg, 8, T);
      Assert (Msg.B8.Dac = 200, "emma dac");
      Assert (Msg.B8.Detail.Kind = Sub8_Emma, "emma kind");
      Assert (Msg.B8.Detail.Emma.Start_Year = 26, "emma start year (since 2000)");
      Assert (Msg.B8.Detail.Emma.End_Year = 26, "emma end year (since 2000)");
      Assert (Msg.B8.Detail.Emma.Start_Hour = 10, "emma start hour");
      Assert (Msg.B8.Detail.Emma.End_Hour = 12, "emma end hour");
      Assert (Msg.B8.Detail.Emma.Start_Lon = 270_000, "emma start lon");
      Assert (Msg.B8.Detail.Emma.Start_Lat = 3_114_000, "emma start lat");
      Assert (Msg.B8.Detail.Emma.End_Lon = 280_000, "emma end lon");
      Assert (Msg.B8.Detail.Emma.Etype = 5, "emma etype");
      Assert (Msg.B8.Detail.Emma.Min = 100, "emma min");
      Assert (Msg.B8.Detail.Emma.Max = -50, "emma max");
      Assert (Msg.B8.Detail.Emma.Wind = 7, "emma wind");

      --  DAC 200 FI 24 water levels (4 gauges).
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn0j611GlPOCrgpQuH00vh57,0*1C", Msg, 8, T);
      Assert (Msg.B8.Detail.Kind = Sub8_Water, "water kind");
      Assert
        (Msg.B8.Detail.Water.Country
           (1 .. Msg.B8.Detail.Water.Country_Len) = "DE",
         "water country");
      Assert (Msg.B8.Detail.Water.Ngauges = 4, "water ngauges");
      Assert (Msg.B8.Detail.Water.Gauges (1).Id = 1_001, "gauge1 id");
      Assert (Msg.B8.Detail.Water.Gauges (1).Level = 250, "gauge1 level");
      Assert (Msg.B8.Detail.Water.Gauges (2).Level = -120, "gauge2 level");
      Assert (Msg.B8.Detail.Water.Gauges (4).Level = 327, "gauge4 level");

      --  DAC 200 FI 10 inland static.
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn0j2Q1LLdu=MR9Pq?aB3rp0,0*2C", Msg, 8, T);
      Assert (Msg.B8.Detail.Kind = Sub8_Static200, "st200 kind");
      Assert
        (Msg.B8.Detail.St200.Vin (1 .. Msg.B8.Detail.St200.Vin_Len) =
           "DE123456",
         "st200 vin");
      Assert (Msg.B8.Detail.St200.Length = 1_100, "st200 length");
      Assert (Msg.B8.Detail.St200.Beam = 114, "st200 beam");
      Assert (Msg.B8.Detail.St200.Ship_Type = 8_010, "st200 ship type");
      Assert (Msg.B8.Detail.St200.Hazard = 2, "st200 hazard");
      Assert (Msg.B8.Detail.St200.Loaded = 1, "st200 loaded");
      Assert (Msg.B8.Detail.St200.Speed_Q, "st200 speed q");
      Assert (not Msg.B8.Detail.St200.Heading_Q, "st200 no heading q");

      --  DAC 200 FI 40 signal stations.
      Check_Ok
        ("!AIVDM,1,1,,A,85Mwmn0j:011rh1O221cA00003P0,0*66", Msg, 8, T);
      Assert (Msg.B8.Detail.Kind = Sub8_Signal40, "sig40 kind");
      Assert (Msg.B8.Detail.Sig40.Lon = 270_000, "sig40 lon");
      Assert (Msg.B8.Detail.Sig40.Lat = 3_114_000, "sig40 lat");
      Assert (Msg.B8.Detail.Sig40.Form = 3, "sig40 form");
      Assert (Msg.B8.Detail.Sig40.Facing = 180, "sig40 facing");
      Assert (Msg.B8.Detail.Sig40.Direction = 2, "sig40 direction");
      Assert (Msg.B8.Detail.Sig40.Status = 7, "sig40 status");
   end Test_Struct8;

   procedure Test_Unknown (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Msg : Decoded_Message;
      Error : Error_Kind;
   begin
       --  Live-corpus triples with no structured layout stay
       --  envelope-only: Structured False, Detail Kind None. The one
       --  exception is the 168-bit DAC1/FI18 short form, which gpsd
       --  accepts (RANGE_CHECK6(168, 1008)) and we decode as clearance.
       --  gpsd FI18 short form (RANGE_CHECK6(168, 1008)): 168-bit
       --  messages carry linkage/time + truncated 8-char portname and
       --  no dest/lon/lat tail, so they decode Structured.
       Check_Ok
         ("!AIVDM,1,1,,B,6h2E3MDrDRiB0580@00000000000,0*04", Msg, 6, T);
       Assert (Msg.MMSI = 2_442_101, "u mmsi");
       Assert (Msg.B6.Seqno = 1, "u seqno");
       Assert (Msg.B6.Dest = 244_615_956, "u dest");
       Assert (Msg.B6.Dac = 1, "dac 1");
       Assert (Msg.B6.Fid = 18, "fid 18");
       Assert (Msg.B6.Data_Bits = 80, "u data bits");
       Assert (Msg.B6.Structured, "u18 short structured");
       Assert (Msg.B6.Detail.Kind = Sub6_Clearance, "u18 clearance");
       Assert (Msg.B6.Detail.Clear.Linkage = 1, "u18 linkage");
       Assert (Msg.B6.Detail.Clear.Month = 0, "u18 month");
       Assert (Msg.B6.Detail.Clear.Day = 0, "u18 day");
       Assert (Msg.B6.Detail.Clear.Hour = 0, "u18 hour");
       Assert (Msg.B6.Detail.Clear.Minute = 0, "u18 minute");
       Assert (Msg.B6.Detail.Clear.Port_Len = 0, "u18 port len");
       Assert (Msg.B6.Detail.Clear.Dest_Len = 0, "u18 no dest");
       Assert (Msg.B6.Data (1) = 16#00#, "u data 1");
       Assert (Msg.B6.Data (2) = 16#40#, "u data 2");

      Check_Ok
        ("!AIVDM,1,1,,A,6h2E3MHrg19P0600@00000000000,0*02", Msg, 6, T);
      Assert (Msg.B6.Seqno = 2, "u32 seqno");
      Assert (Msg.B6.Dest = 246_351_000, "u32 dest");
      Assert (Msg.B6.Dac = 1, "dac 1 (32)");
      Assert (Msg.B6.Fid = 32, "fid 32");
      Assert (Msg.B6.Data_Bits = 80, "u32 data bits");
      Assert (not Msg.B6.Structured, "u32 unstructured");
      Assert (Msg.B6.Detail.Kind = Sub6_None, "u32 detail none");

      Check_Ok
        ("!AIVDM,1,1,,A,63u?;TP0`QJ<06P000,4*43", Msg, 6, T);
      Assert (Msg.MMSI = 265_538_450, "u40 mmsi");
      Assert (Msg.B6.Dac = 1, "dac 1 (40)");
      Assert (Msg.B6.Fid = 40, "fid 40");
      Assert (Msg.B6.Data_Bits = 16, "u40 data bits");
      Assert (not Msg.B6.Structured, "u40 unstructured");
      Assert (Msg.B6.Detail.Kind = Sub6_None, "u40 detail none");
      Assert (Msg.B6.Data (1) = 16#00#, "u40 data 1");
      Assert (Msg.B6.Data (2) = 16#00#, "u40 data 2");

      Check_Ok
        ("!AIVDM,1,1,,A,601uEPprEH2@<P<j00,4*32", Msg, 6, T);
      Assert (Msg.MMSI = 2_053_507, "u200 mmsi");
      Assert (Msg.B6.Dac = 200, "dac 200 (3)");
      Assert (Msg.B6.Fid = 3, "fid 3");
      Assert (Msg.B6.Data_Bits = 16, "u200 data bits");
      Assert (not Msg.B6.Structured, "u200 unstructured");
      Assert (Msg.B6.Detail.Kind = Sub6_None, "u200 detail none");
      Assert (Msg.B6.Data (1) = 16#32#, "u200 data 1");

      Check_Ok
        ("!AIVDM,1,1,,B,6B?n;be:cbapalgc;i6?Ow4,2*4A", Msg, 6, T);
      Assert (Msg.MMSI = 150_834_090, "u669 mmsi");
      Assert (Msg.B6.Seqno = 3, "u669 seqno");
      Assert (Msg.B6.Dac = 669, "dac 669");
      Assert (Msg.B6.Fid = 11, "fid 11 (669)");
      Assert (Msg.B6.Data_Bits = 48, "u669 data bits");
      Assert (not Msg.B6.Structured, "u669 unstructured");
      Assert (Msg.B6.Detail.Kind = Sub6_None, "u669 detail none");
      Assert (Msg.B6.Data (1) = 16#EB#, "u669 data 1");
      Assert (Msg.B6.Data (4) = 16#8F#, "u669 data 4");

      Check_Ok
        ("!AIVDM,1,1,,A,802At?00D000qFap02:lA0b@?3fw0001<:iFP2:rf0cCGp0w00,4*5E",
         Msg, 8, T);
      Assert (Msg.MMSI = 2_391_100, "u8 mmsi");
      Assert (Msg.B8.Dac = 1, "dac 1 (16)");
      Assert (Msg.B8.Fid = 16, "fid 16");
      Assert (Msg.B8.Data_Bits = 240, "u8 data bits");
      Assert (not Msg.B8.Structured, "u8 unstructured");
      Assert (Msg.B8.Detail.Kind = Sub8_None, "u8 detail none");
      Assert (Msg.B8.Data (3) = 16#E5#, "u8 data 3");
      Assert (Msg.B8.Data (4) = 16#6A#, "u8 data 4");

      --  Three-part group, 776-bit DAC 1 FI 16 envelope.
      Decode_Lines3
        ("!AIVDM,3,1,0,A,802UMp@0D002G`lCH2FuR@mE8;;w2d00001h82F0@hm;gh0w00010Wk3<2FG,0*00",
         "!AIVDM,3,2,0,A,ePm;5@0w0000iLBaP2F4khlwAH0w0000u7fUP2G=u0m3T@0w00010W:s02F>,0*72",
         "!AIVDM,3,3,0,A,Ghm4utWw2P,4*27", Msg, Error);
      Assert (Error = None, "u8 multi decodes");
      Assert (Msg.Kind = 8, "u8 multi kind");
      Assert (Msg.MMSI = 2_711_009, "u8 multi mmsi");
      Assert (Msg.B8.Dac = 1, "dac 1 (multi)");
      Assert (Msg.B8.Fid = 16, "fid 16 (multi)");
      Assert (Msg.B8.Data_Bits = 720, "u8 multi data bits");
      Assert (not Msg.B8.Structured, "u8 multi unstructured");
      Assert (Msg.B8.Detail.Kind = Sub8_None, "u8 multi detail none");
      Assert (Msg.B8.Data (2) = 16#02#, "u8 multi data 2");
   end Test_Unknown;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Ais_Tests.Decode_Suite;
