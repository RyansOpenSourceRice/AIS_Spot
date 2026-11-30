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

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Ais_Tests.Decode_Suite;
