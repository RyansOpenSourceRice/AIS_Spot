--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit.Test_Suites; use AUnit.Test_Suites;
with Ais_Tests.Nmea_Suite;
with Ais_Tests.Reassembly_Suite;
with Ais_Tests.Decode_Suite;
with Ais_Tests.Static_Suite;

package body Ais_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (Nmea_Suite.Suite);
      S.Add_Test (Reassembly_Suite.Suite);
      S.Add_Test (Decode_Suite.Suite);
      S.Add_Test (Static_Suite.Suite);
      return S;
   end Suite;

end Ais_Tests;
