--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  NMEA 0183 sentence framing for AIVDM/AIVDO.
--  Parses one line: !AIVDM,t,n,s,c,payload,fill*HH
--  Verifies the XOR checksum; all failures are fail-closed
--  (Error /= None, Sentence zeroed). No exceptions, SPARK Silver.

pragma SPARK_Mode (On);

package Ais_Spot.Nmea is

   Max_Sentence_Length : constant := 82;
   Max_Payload_Chars   : constant := 62;

   type Talker_Kind is (AIVDM, AIVDO);

   subtype Total_Type is Positive range 1 .. 9;
   subtype Num_Type is Positive range 1 .. 9;
   subtype Seq_Type is Natural range 0 .. 9;
   subtype Fill_Type is Natural range 0 .. 5;

   --  Channel is ' ' when the field is empty. Otherwise a single
   --  '0' .. '9' / 'A' .. 'Z' (normally 'A' or 'B').
   type Sentence is record
      Kind        : Talker_Kind := AIVDM;
      Total       : Total_Type := 1;
      Num         : Num_Type := 1;
      Seq         : Seq_Type := 0;
      Channel     : Character := ' ';
      Payload     : String (1 .. Max_Payload_Chars) := [others => ' '];
      Payload_Len : Natural range 0 .. Max_Payload_Chars := 0;
      Fill        : Fill_Type := 0;
   end record;

   procedure Parse_Line
     (Line  : String;
      S     : out Sentence;
      Error : out Error_Kind)
   with
     Pre  => Line'Length in 1 .. Max_Sentence_Length + 2,
     Post =>
       (if Error = None then
          S.Payload_Len in 1 .. Max_Payload_Chars
          and then S.Num <= S.Total
          and then S.Fill <= 5);

end Ais_Spot.Nmea;
