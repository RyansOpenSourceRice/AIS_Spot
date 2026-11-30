--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body Ais_Spot.Text is

   Table : constant String (1 .. 64) :=
     "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_ !""#$%&'()*+,-./0123456789:;<=>?";

   function To_Char (V : Natural) return Character is
   begin
      return Table (V + 1);
   end To_Char;

   function Char_Value (C : Character) return Natural is
   begin
      for I in Table'Range loop
         if Table (I) = C then
            return I - 1;
         end if;
      end loop;
      return 0;
   end Char_Value;

end Ais_Spot.Text;
