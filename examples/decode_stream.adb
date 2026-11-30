--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  decode_stream: read NMEA lines on stdin, decode each complete
--  message, and print one summary line per message.
--  Malformed input is counted on stderr; the loop never raises.
--
--  Build: alr exec -- gprbuild -P examples/examples.gpr
--  Run:   ./bin/decode_stream < feed.nmea

with Ada.Text_IO; use Ada.Text_IO;
with Ais_Spot; use Ais_Spot;
with Ais_Spot.Nmea; use Ais_Spot.Nmea;
with Ais_Spot.Reassemble; use Ais_Spot.Reassemble;
with Ais_Spot.Decode; use Ais_Spot.Decode;

procedure Decode_Stream is
   A : Assembler;
   S : Sentence;
   Complete : Boolean := False;
   Payload : Group_Buffer := [others => ' '];
   Payload_Len : Natural := 0;
   Fill : Fill_Type := 0;
   Msg : Decoded_Message;
   Error : Error_Kind;
   Shown : Natural := 0;
   Dropped : Natural := 0;
begin
   while not End_Of_File loop
      declare
         Line : constant String := Get_Line;
      begin
         if Line'Length = 0 or else Line'Length > 84 then
            if Line'Length > 84 then
               Dropped := Dropped + 1;
            end if;
            goto Next_Line;
         end if;
         Parse_Line (Line, S, Error);
         if Error /= None then
            Dropped := Dropped + 1;
            goto Next_Line;
         end if;
         Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
         if Error /= None then
            Dropped := Dropped + 1;
            goto Next_Line;
         end if;
         if not Complete then
            goto Next_Line;
         end if;
         Msg := Parse_Message (Payload (1 .. Payload_Len), Fill);
         Error := Msg.Status;
         if Error /= None then
            Dropped := Dropped + 1;
            goto Next_Line;
         end if;
         Shown := Shown + 1;
         Put_Line
           ("type" & Msg.Kind'Image & " mmsi" & Msg.MMSI'Image &
            " bits" & Msg.Bit_Length'Image);
         <<Next_Line>>
      end;
   end loop;
   Put_Line
     (Standard_Error,
      "decoded:" & Shown'Image & " dropped:" & Dropped'Image);
end Decode_Stream;
