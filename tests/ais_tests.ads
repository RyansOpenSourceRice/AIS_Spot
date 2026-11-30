--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Root of the AUnit suite tree for ais_spot.

with AUnit.Test_Suites;

package Ais_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Ais_Tests;
