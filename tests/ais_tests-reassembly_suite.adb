--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with Ais_Spot; use Ais_Spot;
with Ais_Spot.Nmea; use Ais_Spot.Nmea;
with Ais_Spot.Reassemble; use Ais_Spot.Reassemble;

package body Ais_Tests.Reassembly_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Single_Completes (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Two_Part_Group (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Out_Of_Order (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Seq_Mismatch (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Fill_On_First (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Single_Supersedes (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Reassembly");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Single_Completes'Access, "single sentence completes");
      Registration.Register_Routine
        (T, Test_Two_Part_Group'Access, "two-part group reassembles");
      Registration.Register_Routine
        (T, Test_Out_Of_Order'Access, "second-before-first rejected");
      Registration.Register_Routine
        (T, Test_Seq_Mismatch'Access, "seq mismatch rejected");
      Registration.Register_Routine
        (T, Test_Fill_On_First'Access, "fill on first rejected");
      Registration.Register_Routine
        (T, Test_Single_Supersedes'Access, "single supersedes partial");
   end Register_Tests;

   T1_Line : constant String :=
     "!AIVDM,1,1,,A,12wd=J@01Go?O5hEa3c8ans20000,0*07";
   T5_A : constant String :=
     "!AIVDM,2,1,1,A,52wd=J@0Bm`ML@77;?@EP4m0hF1HE=<Dj37;?CE6,0*3C";
   T5_B : constant String :=
     "!AIVDM,2,2,1,A,1PR576v`?F4kkAEj1DQH4ShA4p88880,2*71";
   T5_Badfill : constant String :=
     "!AIVDM,2,1,1,A,52wd=J@0Bm`ML@77;?@EP4m0hF1HE=<Dj37;?CE6,1*3D";
   T5_B_Seq2 : constant String :=
     "!AIVDM,2,2,2,A,1PR576v`?F4kkAEj1DQH4ShA4p88880,2*72";

   procedure Feed_Line
     (A : in out Assembler; Line : String; Complete : out Boolean;
      Payload : out Group_Buffer; Payload_Len : out Natural;
      Fill : out Fill_Type; Error : out Error_Kind)
   is
      S : Sentence;
      P_Error : Error_Kind;
   begin
      Parse_Line (Line, S, P_Error);
      Assert (P_Error = None, "nmea parses: " & Line);
      Feed (A, S, Complete, Payload, Payload_Len, Fill, Error);
   end Feed_Line;

   procedure Test_Single_Completes (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind;
   begin
      Feed_Line (A, T1_Line, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = None, "single ok");
      Assert (Complete, "single completes");
      Assert (Payload_Len = 28, "28 payload chars");
      Assert (Fill = 0, "fill 0");
   end Test_Single_Completes;

   procedure Test_Two_Part_Group (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind;
   begin
      Feed_Line (A, T5_A, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = None, "first ok");
      Assert (not Complete, "first does not complete");
      Feed_Line (A, T5_B, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = None, "second ok");
      Assert (Complete, "second completes");
      Assert (Payload_Len = 71, "71 payload chars");
      Assert (Fill = 2, "fill 2");
      Assert
        (Payload (1 .. 40) = "52wd=J@0Bm`ML@77;?@EP4m0hF1HE=<Dj37;?CE6",
         "first part echo");
      Assert
        (Payload (41 .. 71) = "1PR576v`?F4kkAEj1DQH4ShA4p88880",
         "second part echo");
   end Test_Two_Part_Group;

   procedure Test_Out_Of_Order (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind;
   begin
      Feed_Line (A, T5_B, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = Bad_Reassembly, "second-before-first rejected");
      Assert (not Complete, "no completion");
   end Test_Out_Of_Order;

   procedure Test_Seq_Mismatch (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind;
   begin
      Feed_Line (A, T5_A, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = None, "first ok");
      Feed_Line
        (A, T5_B_Seq2, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = Bad_Reassembly, "seq mismatch rejected");
   end Test_Seq_Mismatch;

   procedure Test_Fill_On_First (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind;
   begin
      Feed_Line (A, T5_Badfill, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = Bad_Reassembly, "fill on first rejected");
   end Test_Fill_On_First;

   procedure Test_Single_Supersedes (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : Assembler;
      Complete : Boolean := False;
      Payload : Group_Buffer := [others => ' '];
      Payload_Len : Natural := 0;
      Fill : Fill_Type := 0;
      Error : Error_Kind;
   begin
      Feed_Line (A, T5_A, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = None, "first ok");
      Feed_Line (A, T1_Line, Complete, Payload, Payload_Len, Fill, Error);
      Assert (Error = None, "single after partial ok");
      Assert (Complete, "single completes");
      Assert (Payload_Len = 28, "single payload wins");
   end Test_Single_Supersedes;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Ais_Tests.Reassembly_Suite;
