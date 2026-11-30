--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  AIS 6-bit text (ITU-R M.1371 Table 47): 6-bit value to character.
--  Total function, no failure mode. Used by the message decoders for
--  callsign, name, destination, vendor, and safety-text fields.

pragma SPARK_Mode (On);

package Ais_Spot.Text is

   function To_Char (V : Natural) return Character
   with Pre => V < 64;

   --  Inverse lookup: 6-bit value of a Table 47 character, 0 when absent.
   function Char_Value (C : Character) return Natural
   with Post => Char_Value'Result < 64;

end Ais_Spot.Text;
