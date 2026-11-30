--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with Ais_Spot; use Ais_Spot;
with Ais_Spot.Nmea; use Ais_Spot.Nmea;

package body Ais_Tests.Nmea_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Valid_Single (T : in out Test_Cases.Test_Case'Class);
   procedure Test_CRLF_Stripped (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Dollar_Talker (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Bad_Checksum (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Bad_Kind (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Num_Over_Total (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Bad_Fill (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Empty_Payload (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Missing_Star (T : in out Test_Cases.Test_Case'Class);
   procedure Test_AIVDO_Kind (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("NMEA framing");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Valid_Single'Access, "valid single sentence parses");
      Registration.Register_Routine
        (T, Test_CRLF_Stripped'Access, "trailing CRLF stripped");
      Registration.Register_Routine
        (T, Test_Dollar_Talker'Access, "$ talker accepted");
      Registration.Register_Routine
        (T, Test_Bad_Checksum'Access, "bad checksum rejected");
      Registration.Register_Routine
        (T, Test_Bad_Kind'Access, "bad talker kind rejected");
      Registration.Register_Routine
        (T, Test_Num_Over_Total'Access, "num > total rejected");
      Registration.Register_Routine
        (T, Test_Bad_Fill'Access, "fill > 5 rejected");
      Registration.Register_Routine
        (T, Test_Empty_Payload'Access, "empty payload rejected");
      Registration.Register_Routine
        (T, Test_Missing_Star'Access, "missing checksum rejected");
      Registration.Register_Routine
        (T, Test_AIVDO_Kind'Access, "AIVDO kind parsed");
   end Register_Tests;

   T1_Line : constant String :=
     "!AIVDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*07";

   procedure Test_Valid_Single (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line (T1_Line, S, Error);
      Assert (Error = None, "parse ok");
      Assert (S.Kind = AIVDM, "kind aivdm");
      Assert (S.Total = 1, "total 1");
      Assert (S.Num = 1, "num 1");
      Assert (S.Seq = 0, "empty seq is 0");
      Assert (S.Channel = 'A', "channel A");
      Assert (S.Payload_Len = 28, "payload 28 chars");
      Assert (S.Fill = 0, "fill 0");
      Assert
        (S.Payload (1 .. S.Payload_Len) = "12wd=J@01Go?O5hEa3c8ans20000",
         "payload echo");
   end Test_Valid_Single;

   procedure Test_CRLF_Stripped (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line (T1_Line & ASCII.CR & ASCII.LF, S, Error);
      Assert (Error = None, "crlf ok");
      Assert (S.Payload_Len = 28, "payload 28 chars");
   end Test_CRLF_Stripped;

   procedure Test_Dollar_Talker (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Line : String := T1_Line;
      S : Sentence;
      Error : Error_Kind;
   begin
      Line (Line'First) := '$';
      Parse_Line (Line, S, Error);
      Assert (Error = None, "dollar talker ok");
   end Test_Dollar_Talker;

   procedure Test_Bad_Checksum (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line
        ("!AIVDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*00", S, Error);
      Assert (Error = Bad_Checksum, "bad checksum");
   end Test_Bad_Checksum;

   procedure Test_Bad_Kind (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line
        ("!GPSDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*1D", S, Error);
      Assert (Error = Bad_Sentence, "gpsdm rejected as sentence");
   end Test_Bad_Kind;

   procedure Test_Num_Over_Total (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line ("!AIVDM,1,2,,A,12wd=J@01Go?O5hE,0*43", S, Error);
      Assert (Error = Bad_Sentence, "num 2 of 1 rejected");
   end Test_Num_Over_Total;

   procedure Test_Bad_Fill (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line ("!AIVDM,1,1,,A,12wd=J@01Go?O5hE,6*46", S, Error);
      Assert (Error = Bad_Sentence, "fill 6 rejected");
   end Test_Bad_Fill;

   procedure Test_Empty_Payload (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line ("!AIVDM,1,1,,A,,0*26", S, Error);
      Assert (Error = Bad_Sentence, "empty payload rejected");
   end Test_Empty_Payload;

   procedure Test_Missing_Star (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line ("!AIVDM,1,1,,A,12wd=J@01Go?O5hE,007", S, Error);
      Assert (Error = Bad_Sentence, "missing star rejected");
   end Test_Missing_Star;

   procedure Test_AIVDO_Kind (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : Sentence;
      Error : Error_Kind;
   begin
      Parse_Line
        ("!AIVDO,1,1,,A,K8VSqb8Ph>@m2njj,0*0E", S, Error);
      Assert (Error = None, "aivdo ok");
      Assert (S.Kind = AIVDO, "kind aivdo");
   end Test_AIVDO_Kind;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Ais_Tests.Nmea_Suite;
