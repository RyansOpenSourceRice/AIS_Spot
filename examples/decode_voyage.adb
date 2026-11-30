--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  decode_voyage: reassemble a two-sentence static/voyage report
--  (type 5) and print name, callsign, destination, and draught.
--
--  Build: alr exec -- gprbuild -P examples/examples.gpr
--  Run:   ./bin/decode_voyage

with Ada.Text_IO; use Ada.Text_IO;
with Ais_Spot; use Ais_Spot;
with Ais_Spot.Nmea; use Ais_Spot.Nmea;
with Ais_Spot.Reassemble; use Ais_Spot.Reassemble;
with Ais_Spot.Decode; use Ais_Spot.Decode;

procedure Decode_Voyage is
   L1 : constant String :=
     "!AIVDM,2,1,1,A,52wd=J@0Bm`ML@77;?@EP4m0hF1HE=<Dj37;?CE6,0*3C";
   L2 : constant String :=
     "!AIVDM,2,2,1,A,1PR576v`?F4kkAEj1DQH4ShA4p88880,2*71";
   S : Sentence;
   A : Assembler;
   Complete : Boolean := False;
   Payload : Group_Buffer := [others => ' '];
   Payload_Len : Natural := 0;
   Fill : Fill_Type := 0;
   Msg : Decoded_Message;
   Error : Error_Kind;
begin
   Parse_Line (L1, S, Error);
   if Error /= None then
      Put_Line ("NMEA parse failed (1)");
      return;
   end if;
   Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
   if Error /= None or Complete then
      Put_Line ("reassembly failed (1)");
      return;
   end if;
   Parse_Line (L2, S, Error);
   if Error /= None then
      Put_Line ("NMEA parse failed (2)");
      return;
   end if;
   Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
   if Error /= None or not Complete then
      Put_Line ("reassembly failed (2)");
      return;
   end if;
   Msg := Parse_Message (Payload (1 .. Payload_Len), Fill);
   Error := Msg.Status;
   if Error /= None then
      Put_Line ("decode failed");
      return;
   end if;
   Put_Line ("MMSI:" & Msg.MMSI'Image);
   Put_Line ("IMO:" & Msg.Voy.Imo'Image);
   Put_Line
     ("name: " & Msg.Voy.Name (1 .. Msg.Voy.Name_Len));
   Put_Line
     ("callsign: " & Msg.Voy.Callsign (1 .. Msg.Voy.Call_Len));
   Put_Line
     ("destination: " & Msg.Voy.Dest (1 .. Msg.Voy.Dest_Len));
   Put_Line ("draught (1/10 m):" & Msg.Voy.Draught'Image);
end Decode_Voyage;
