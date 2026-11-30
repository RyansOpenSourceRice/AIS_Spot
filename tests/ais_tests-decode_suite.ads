--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Message decoder suite: one vector per message type 1 .. 27 plus
--  malformed-input cases. Vectors were produced by an independent
--  Python oracle (field order per ITU-R M.1371, offsets cross-checked
--  against gpsd driver_ais.c).

with AUnit.Test_Suites;

package Ais_Tests.Decode_Suite is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Ais_Tests.Decode_Suite;
