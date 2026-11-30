--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body Ais_Spot.Reassemble is

   use type Nmea.Talker_Kind;

   procedure Reset (A : in out Assembler) is
   begin
      A.Active := False;
      A.Kind := Nmea.AIVDM;
      A.Total := 1;
      A.Next := 1;
      A.Seq := 0;
      A.Channel := ' ';
      A.Payload := [others => ' '];
      A.Len := 0;
      A.Last_Fill := 0;
   end Reset;

   procedure Feed
     (A           : in out Assembler;
      S           : Nmea.Sentence;
      Complete    : out Boolean;
      Payload     : out Group_Buffer;
      Payload_Len : out Natural;
      Fill        : out Nmea.Fill_Type;
      Error       : out Error_Kind)
   is
   begin
      Payload := [others => ' '];
      Payload_Len := 0;
      Fill := 0;
      Complete := False;
      Error := Bad_Reassembly;

      if S.Payload_Len = 0 then
         Reset (A);
         return;
      end if;

      if S.Total = 1 then
         --  Single sentence: completes immediately and supersedes
         --  any pending group.
         if S.Num /= 1 then
            Reset (A);
            return;
         end if;
         Payload (1 .. S.Payload_Len) := S.Payload (1 .. S.Payload_Len);
         Payload_Len := S.Payload_Len;
         Fill := S.Fill;
         Complete := True;
         Error := None;
         Reset (A);
         return;
      end if;

      if S.Num > S.Total then
         Reset (A);
         return;
      end if;

      if S.Num = 1 then
         --  Start of a new group; supersedes any pending group.
         --  Fill bits are only meaningful on the last sentence.
         if S.Fill /= 0 then
            Reset (A);
            return;
         end if;
         Reset (A);
         A.Active := True;
         A.Kind := S.Kind;
         A.Total := S.Total;
         A.Next := 2;
         A.Seq := S.Seq;
         A.Channel := S.Channel;
         A.Payload (1 .. S.Payload_Len) := S.Payload (1 .. S.Payload_Len);
         A.Len := S.Payload_Len;
         A.Last_Fill := 0;
         Error := None;
         return;
      end if;

      --  Continuation: the pending group must match on every key and
      --  arrive in order.
      if not A.Active
        or else S.Kind /= A.Kind
        or else S.Total /= A.Total
        or else S.Seq /= A.Seq
        or else S.Channel /= A.Channel
        or else S.Num /= A.Next
      then
         Reset (A);
         return;
      end if;
      if S.Num < S.Total and then S.Fill /= 0 then
         Reset (A);
         return;
      end if;
      if A.Len + S.Payload_Len > Max_Group_Chars then
         Reset (A);
         return;
      end if;

      A.Payload (A.Len + 1 .. A.Len + S.Payload_Len) :=
        S.Payload (1 .. S.Payload_Len);
      A.Len := A.Len + S.Payload_Len;

      if S.Num = S.Total then
         Payload (1 .. A.Len) := A.Payload (1 .. A.Len);
         Payload_Len := A.Len;
         Fill := S.Fill;
         Complete := True;
         Error := None;
         Reset (A);
      else
         A.Next := A.Next + 1;
         Error := None;
      end if;
   end Feed;

end Ais_Spot.Reassemble;
