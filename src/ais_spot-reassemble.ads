--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Multi-sentence reassembly for AIVDM/AIVDO groups.
--  Single-sentence messages complete immediately. Multi-sentence groups
--  are keyed on (talker, channel, sequential id, total) and must arrive
--  in order with matching keys; anything else is Bad_Reassembly and the
--  partial group is discarded (fail-closed). Only one pending group is
--  tracked; a new group supersedes it. No exceptions, SPARK Silver.

pragma SPARK_Mode (On);

with Ais_Spot.Nmea;

package Ais_Spot.Reassemble is

   --  Nine sentences of at most 62 payload characters each.
   Max_Group_Chars : constant := 558;

   subtype Group_Buffer is String (1 .. Max_Group_Chars);

   type Assembler is record
      Active    : Boolean := False;
      Kind      : Nmea.Talker_Kind := Nmea.AIVDM;
      Total     : Nmea.Total_Type := 1;
      Next      : Nmea.Num_Type := 1;
      Seq       : Nmea.Seq_Type := 0;
      Channel   : Character := ' ';
      Payload   : Group_Buffer := [others => ' '];
      Len       : Natural range 0 .. Max_Group_Chars := 0;
      Last_Fill : Nmea.Fill_Type := 0;
   end record;

   procedure Reset (A : in out Assembler);

   procedure Feed
     (A           : in out Assembler;
      S           : Nmea.Sentence;
      Complete    : out Boolean;
      Payload     : out Group_Buffer;
      Payload_Len : out Natural;
      Fill        : out Nmea.Fill_Type;
      Error       : out Error_Kind)
   with
     Post =>
       (if Error = None and then Complete then
          Payload_Len in 1 .. Max_Group_Chars
          and then Fill <= 5);

end Ais_Spot.Reassemble;
