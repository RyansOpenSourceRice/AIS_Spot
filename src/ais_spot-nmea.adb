--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;

package body Ais_Spot.Nmea is

   function Find_Comma
     (Buf   : String;
      From  : Positive;
      Limit : Natural) return Natural
   with
     Pre  => Buf'First = 1
       and then Buf'Last <= Max_Sentence_Length + 2
       and then From <= Buf'Last + 1
       and then Limit <= Buf'Last,
     Post => Find_Comma'Result <= Limit
   is
   begin
      --  Null range when From > Limit: falls through to 0.
      for I in From .. Limit loop
         pragma Loop_Invariant (I <= Limit);
         if Buf (I) = ',' then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Comma;

   procedure Hex_Nibble (C : Character; V : out Natural; Ok : out Boolean) is
   begin
      V := 0;
      Ok := True;
      if C in '0' .. '9' then
         V := Character'Pos (C) - Character'Pos ('0');
      elsif C in 'A' .. 'F' then
         V := Character'Pos (C) - Character'Pos ('A') + 10;
      elsif C in 'a' .. 'f' then
         V := Character'Pos (C) - Character'Pos ('a') + 10;
      else
         Ok := False;
      end if;
   end Hex_Nibble;

   procedure Parse_Line
     (Line  : String;
      S     : out Sentence;
      Error : out Error_Kind)
   is
      Len : constant Natural := Line'Length;
      Buf : String (1 .. Max_Sentence_Length + 2) := [others => ' '];
      Eff : Natural := 0;
      Star : Natural := 0;
      C1, C2, C3, C4, C5, C6 : Natural;
      Acc : Unsigned_8 := 0;
      H1, H2 : Natural;
      H_Ok : Boolean;
      PLen : Natural;
      D : Natural;
   begin
      S :=
        (Kind        => AIVDM,
         Total       => 1,
         Num         => 1,
         Seq         => 0,
         Channel     => ' ',
         Payload     => [others => ' '],
         Payload_Len => 0,
         Fill        => 0);
      Error := Bad_Sentence;

      --  Normalize to 1-based indexing: slice copy needs no arithmetic
      --  on Line'First, so arbitrary caller bounds cannot overflow.
      Buf (1 .. Len) := Line;
      Eff := Len;

      --  Strip at most one CR/LF pair (transports append line endings).
      for K in 1 .. 2 loop
         exit when Eff < 1;
         exit when Buf (Eff) /= ASCII.CR and then Buf (Eff) /= ASCII.LF;
         Eff := Eff - 1;
      end loop;
      if Eff < 1 or else Eff > Max_Sentence_Length then
         return;
      end if;
      if Buf (1) /= '!' and then Buf (1) /= '$' then
         return;
      end if;

      for I in 2 .. Eff loop
         pragma Loop_Invariant (I <= Eff);
         if Buf (I) = '*' then
            Star := I;
            exit;
         end if;
      end loop;
      if Star = 0 then
         return;
      end if;
      pragma Assert (Star >= 2);
      pragma Assert (Star <= Eff);
      if Eff - Star /= 2 then
         return;
      end if;

      --  XOR checksum over the body (between '!'/'$' and '*').
      for I in 2 .. Star - 1 loop
         pragma Loop_Invariant (I <= Star - 1);
         Acc := Acc xor Unsigned_8 (Character'Pos (Buf (I)));
      end loop;
      Hex_Nibble (Buf (Star + 1), H1, H_Ok);
      if not H_Ok then
         return;
      end if;
      Hex_Nibble (Buf (Star + 2), H2, H_Ok);
      if not H_Ok then
         return;
      end if;
      if Acc /= Unsigned_8 (H1 * 16 + H2) then
         Error := Bad_Checksum;
         return;
      end if;

      --  Seven fields, six commas. Positions are fully determined by
      --  the fixed one-char fields around them.
      C1 := Find_Comma (Buf, 2, Star - 1);
      if C1 /= 7 then
         return;
      end if;
      if Buf (2 .. 6) /= "AIVDM" and then Buf (2 .. 6) /= "AIVDO" then
         return;
      end if;
      C2 := Find_Comma (Buf, C1 + 1, Star - 1);
      if C2 /= C1 + 2 then
         return;
      end if;
      C3 := Find_Comma (Buf, C2 + 1, Star - 1);
      if C3 /= C2 + 2 then
         return;
      end if;
      C4 := Find_Comma (Buf, C3 + 1, Star - 1);
      if C4 /= C3 + 1 and then C4 /= C3 + 2 then
         return;
      end if;
      C5 := Find_Comma (Buf, C4 + 1, Star - 1);
      if C5 /= C4 + 1 and then C5 /= C4 + 2 then
         return;
      end if;
      C6 := Find_Comma (Buf, C5 + 1, Star - 1);
      if C6 = 0 or else C6 <= C5 + 1 then
         return;
      end if;
      if Star /= C6 + 2 then
         return;
      end if;

      if Buf (2 .. 6) = "AIVDO" then
         S.Kind := AIVDO;
      end if;

      if Buf (C1 + 1) not in '0' .. '9' then
         return;
      end if;
      D := Character'Pos (Buf (C1 + 1)) - Character'Pos ('0');
      if D not in 1 .. 9 then
         return;
      end if;
      S.Total := Total_Type (D);

      if Buf (C2 + 1) not in '0' .. '9' then
         return;
      end if;
      D := Character'Pos (Buf (C2 + 1)) - Character'Pos ('0');
      if D not in 1 .. 9 then
         return;
      end if;
      S.Num := Num_Type (D);
      if S.Num > S.Total then
         return;
      end if;

      if C4 = C3 + 2 then
         if Buf (C3 + 1) not in '0' .. '9' then
            return;
         end if;
         D := Character'Pos (Buf (C3 + 1)) - Character'Pos ('0');
         if D not in 0 .. 9 then
            return;
         end if;
         S.Seq := Seq_Type (D);
      end if;

      if C5 = C4 + 2 then
         if Buf (C4 + 1) not in '0' .. '9'
           and then Buf (C4 + 1) not in 'A' .. 'Z'
         then
            return;
         end if;
         S.Channel := Buf (C4 + 1);
      end if;

      PLen := C6 - C5 - 1;
      if PLen not in 1 .. Max_Payload_Chars then
         return;
      end if;
      S.Payload (1 .. PLen) := Buf (C5 + 1 .. C6 - 1);
      S.Payload_Len := PLen;

      if Buf (C6 + 1) not in '0' .. '9' then
         return;
      end if;
      D := Character'Pos (Buf (C6 + 1)) - Character'Pos ('0');
      if D not in 0 .. 5 then
         return;
      end if;
      S.Fill := Fill_Type (D);

      Error := None;
   end Parse_Line;

end Ais_Spot.Nmea;
