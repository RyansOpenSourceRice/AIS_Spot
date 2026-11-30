--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  decode_single: parse one NMEA line carrying a Class-A position
--  report (type 1) and print MMSI, position, speed, and course.
--
--  Build: alr exec -- gprbuild -P examples/examples.gpr
--  Run:   ./bin/decode_single

with Ada.Text_IO; use Ada.Text_IO;
with Ais_Spot; use Ais_Spot;
with Ais_Spot.Nmea; use Ais_Spot.Nmea;
with Ais_Spot.Reassemble; use Ais_Spot.Reassemble;
with Ais_Spot.Decode; use Ais_Spot.Decode;

procedure Decode_Single is
   Line : constant String :=
     "!AIVDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*07";
   S : Sentence;
   A : Assembler;
   Complete : Boolean := False;
   Payload : Group_Buffer := [others => ' '];
   Payload_Len : Natural := 0;
   Fill : Fill_Type := 0;
   Msg : Decoded_Message;
   Error : Error_Kind;
begin
   Parse_Line (Line, S, Error);
   if Error /= None then
      Put_Line ("NMEA parse failed");
      return;
   end if;
   Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
   if Error /= None or not Complete then
      Put_Line ("reassembly failed");
      return;
   end if;
   Msg := Parse_Message (Payload (1 .. Payload_Len), Fill);
   Error := Msg.Status;
   if Error /= None then
      Put_Line ("decode failed");
      return;
   end if;
   Put_Line ("kind:" & Msg.Kind'Image);
   Put_Line ("MMSI:" & Msg.MMSI'Image);
   Put_Line ("SOG (1/10 kn):" & Msg.Pos.Speed'Image);
   Put_Line ("lon (1/10000 min):" & Msg.Pos.Lon'Image);
   Put_Line ("lat (1/10000 min):" & Msg.Pos.Lat'Image);
   Put_Line ("lon (deg):" & Float'Image (Lon_To_Degrees (Msg.Pos.Lon)));
   Put_Line ("lat (deg):" & Float'Image (Lat_To_Degrees (Msg.Pos.Lat)));
   Put_Line ("COG (1/10 deg):" & Msg.Pos.Course'Image);
end Decode_Single;
