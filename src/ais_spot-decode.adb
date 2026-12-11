--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

with Spark_Bits.Armor;
with Spark_Bits.Cursor;
with Ais_Spot.Text;

package body Ais_Spot.Decode is

   use type Cursor.Cursor;

   function To_Signed (Value : Unsigned_32; Bits : Natural) return Integer_32
   is
      Half : constant Unsigned_32 := Shift_Left (Unsigned_32'(1), Bits - 1);
      Full : constant Unsigned_32 := Shift_Left (Half, 1);
      M : constant Unsigned_32 := Value mod Full;
   begin
      if M >= Half then
         return Integer_32 (M - Half) - Integer_32 (Half);
      else
         return Integer_32 (M);
      end if;
   end To_Signed;

   function Lon_To_Degrees (Minutes_10000 : Integer_32) return Float is
   begin
      return Float (Minutes_10000) / 600_000.0;
   end Lon_To_Degrees;

   function Lat_To_Degrees (Minutes_10000 : Integer_32) return Float is
   begin
      return Float (Minutes_10000) / 600_000.0;
   end Lat_To_Degrees;

   function Is_Auxiliary (MMSI : Unsigned_32) return Boolean is
   begin
      return MMSI in 98_000_000 .. 98_999_999;
   end Is_Auxiliary;

   --  ---- Bit-stream plumbing over Spark_Bits.Cursor.
   --
   --  The payload bit count is rarely a multiple of 8, but the cursor
   --  requires Total_Bits = Buf'Length * 8. The buffer is therefore
   --  always a full 419 bytes zero-padded, and every read below is
   --  additionally guarded against Real_Bits so padding is unreadable.

   procedure Get_32
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      N         : Positive;
      Value     : out Unsigned_32;
      Error     : out Error_Kind)
   with
     Pre  => N <= 32
       and then Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos <= Real_Bits
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then
          Cur.Pos = Cur.Pos'Old + N
          and then Cur.Pos <= Real_Bits
          and then Cur.Total_Bits = Cur.Total_Bits'Old
        else Cur = Cur'Old)
   is
      Raw : Unsigned_32 := 0;
      C_Error : Spark_Bits.Error_Kind := Spark_Bits.Truncated;
   begin
      Value := 0;
      if N > Real_Bits - Cur.Pos then
         Error := Truncated;
         return;
      end if;
      pragma Assert (N <= Cursor.Remaining (Cur));
      Cursor.Read_U32 (Buf, Cur, N, Raw, C_Error);
      case C_Error is
         when Spark_Bits.None =>
            Value := Raw;
            Error := None;
         when Spark_Bits.Truncated =>
            Error := Truncated;
         when Spark_Bits.Bad_Char | Spark_Bits.Bad_Checksum =>
            Error := Truncated;
      end case;
   end Get_32;

   procedure Get_64
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      N         : Positive;
      Value     : out Unsigned_64;
      Error     : out Error_Kind)
   with
     Pre  => N <= 64
       and then Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos <= Real_Bits
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then
          Cur.Pos = Cur.Pos'Old + N
          and then Cur.Pos <= Real_Bits
          and then Cur.Total_Bits = Cur.Total_Bits'Old
        else Cur = Cur'Old)
   is
      Raw : Unsigned_64 := 0;
      C_Error : Spark_Bits.Error_Kind := Spark_Bits.Truncated;
   begin
      Value := 0;
      if N > Real_Bits - Cur.Pos then
         Error := Truncated;
         return;
      end if;
      pragma Assert (N <= Cursor.Remaining (Cur));
      Cursor.Read_U64 (Buf, Cur, N, Raw, C_Error);
      case C_Error is
         when Spark_Bits.None =>
            Value := Raw;
            Error := None;
         when Spark_Bits.Truncated =>
            Error := Truncated;
         when Spark_Bits.Bad_Char | Spark_Bits.Bad_Checksum =>
            Error := Truncated;
      end case;
   end Get_64;

   procedure Get_Bool
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      Value     : out Boolean;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos <= Real_Bits
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then
          Cur.Pos = Cur.Pos'Old + 1
          and then Cur.Pos <= Real_Bits
          and then Cur.Total_Bits = Cur.Total_Bits'Old
        else Cur = Cur'Old)
   is
      Raw : Unsigned_32 := 0;
   begin
      Value := False;
      Get_32 (Buf, Cur, Real_Bits, 1, Raw, Error);
      if Error = None and then Raw /= 0 then
         Value := True;
      end if;
   end Get_Bool;

    procedure Skip_Bits
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       N         : Natural;
       Error     : out Error_Kind)
    with
      Pre  => N <= 1_008
       and then Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos <= Real_Bits
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then
          Cur.Pos = Cur.Pos'Old + N
          and then Cur.Pos <= Real_Bits
          and then Cur.Total_Bits = Cur.Total_Bits'Old
        else Cur = Cur'Old)
   is
   begin
      if N > Real_Bits - Cur.Pos then
         Error := Truncated;
         return;
      end if;
      pragma Assert (N <= Cursor.Remaining (Cur));
      Cursor.Skip (Buf, Cur, N);
      Error := None;
   end Skip_Bits;

   procedure Get_Text_Field
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      Count     : Natural;
      Text      : out String;
      Last      : out Natural;
      Error     : out Error_Kind)
   with
     Pre  => Count <= 200
       and then Count <= Text'Length
       and then Text'First = 1
       and then Count * 6 <= Real_Bits - Cur.Pos
       and then Cur.Pos <= Real_Bits
       and then Real_Bits <= Cur.Total_Bits
       and then Cursor.Buffer_Matches (Buf, Cur),
     Post =>
       (if Error = None then
          Cur.Pos = Cur.Pos'Old + Count * 6
          and then Cur.Total_Bits = Cur.Total_Bits'Old
          and then Last <= Count)
   is
      Stored : Natural := 0;
      Stop : Boolean := False;
      Raw : Unsigned_32 := 0;
      V : Natural := 0;
      C : Character := ' ';
      Init_Pos : constant Bit_Count := Cur.Pos;
      Init_Total : constant Bit_Count := Cur.Total_Bits;
   begin
      for I in Text'Range loop
         Text (I) := ' ';
      end loop;
      Last := 0;
      Error := None;
      if Count = 0 then
         return;
      end if;
      for I in 1 .. Count loop
         pragma Loop_Invariant (Stored <= I - 1);
         pragma Loop_Invariant (Cur.Pos = Init_Pos + Bit_Count ((I - 1) * 6));
         pragma Loop_Invariant (Cur.Total_Bits = Init_Total);
         Get_32 (Buf, Cur, Real_Bits, 6, Raw, Error);
         if Error /= None then
            return;
         end if;
         V := Natural (Raw mod 64);
         C := Ais_Spot.Text.To_Char (V);
         if C = '@' then
            Stop := True;
         elsif not Stop then
            Text (Text'First + Stored) := C;
            Stored := Stored + 1;
         end if;
      end loop;
      --  Right-trim spaces (gpsd-compatible text handling).
      while Stored > 0
        and then Text (Text'First + Stored - 1) = ' '
      loop
         pragma Loop_Variant (Decreases => Stored);
         pragma Loop_Invariant (Stored <= Count);
         Stored := Stored - 1;
      end loop;
      Last := Stored;
   end Get_Text_Field;

   procedure Get_Data_Field
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      Data_Bits : Natural;
      Data      : out Bin_Data_Buffer;
      Error     : out Error_Kind)
   with
     Pre  => Data_Bits <= 1_008
       and then Data'Length >= 126
       and then Data'First = 1
       and then Data_Bits <= Real_Bits - Cur.Pos
       and then Cur.Pos <= Real_Bits
       and then Real_Bits <= Cur.Total_Bits
       and then Cursor.Buffer_Matches (Buf, Cur),
     Post =>
       (if Error = None then
          Cur.Pos = Cur.Pos'Old + Data_Bits
          and then Cur.Total_Bits = Cur.Total_Bits'Old)
   is
      Full : constant Natural := Data_Bits / 8;
      Remainder : constant Natural := Data_Bits mod 8;
      Raw : Unsigned_32 := 0;
      Init_Pos : constant Bit_Count := Cur.Pos;
      Init_Total : constant Bit_Count := Cur.Total_Bits;
   begin
      for I in Data'Range loop
         Data (I) := 0;
      end loop;
      Error := None;
      for I in 1 .. Full loop
         pragma Loop_Invariant (I <= Full + 1);
         pragma Loop_Invariant
           (Cur.Pos = Init_Pos + Bit_Count ((I - 1) * 8));
         pragma Loop_Invariant (Cur.Total_Bits = Init_Total);
         Get_32 (Buf, Cur, Real_Bits, 8, Raw, Error);
         if Error /= None then
            return;
         end if;
         Data (Data'First + I - 1) := Unsigned_8 (Raw and 16#FF#);
      end loop;
      if Remainder > 0 then
         Get_32 (Buf, Cur, Real_Bits, Remainder, Raw, Error);
         if Error /= None then
            return;
         end if;
         declare
            Mask : constant Unsigned_32 := 2 ** Remainder - 1;
            Byte_V : constant Unsigned_32 :=
              Shift_Left (Raw and Mask, 8 - Remainder) and 16#FF#;
         begin
            Data (Data'First + Full) := Unsigned_8 (Byte_V);
         end;
      end if;
   end Get_Data_Field;

    --  v0.2.0 DAC/FID-structured subtype parsers (frozen set only).
    --  Each parses the data region of an envelope (Pos = 88 for type 6,
    --  Pos = 56 for type 8) and consumes through Real_Bits (spare included).
    --  Fail-closed: any short read returns Error /= None and the caller
    --  keeps the unstructured envelope. Raw values only, no validation,
    --  except Static200 hazard (gpsd drops hazard > 5).

    function To_Sign_Mag (Value : Unsigned_32) return Emma_Value is
      V9 : constant Unsigned_32 := Value mod 512;
    begin
      if V9 >= 256 then
         return -Emma_Value (V9 - 256);
      else
         return Emma_Value (V9);
      end if;
    end To_Sign_Mag;

    procedure Parse_Dci
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Dci_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then (Real_Bits = 144 or else Real_Bits = 360)
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Last_Port, Last, Error);
       if Error /= None then return; end if;
       R.Last_Port_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.L_Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.L_Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.L_Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.L_Minute := V;
       if Real_Bits = 144 then
          Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
          return;
       end if;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Next_Port, Last, Error);
       if Error /= None then return; end if;
       R.Next_Port_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.N_Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.N_Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.N_Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.N_Minute := V;
       Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Dangerous, Last, Error);
       if Error /= None then return; end if;
       R.Dangerous_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 4, R.Imd, Last, Error);
       if Error /= None then return; end if;
       R.Imd_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 13, V, Error);
       if Error /= None then return; end if;
       R.Un_Id := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Amount := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Unit := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Dci;

    procedure Parse_Persons
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Persons_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then (Real_Bits = 104 or else Real_Bits = 289)
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 13, V, Error);
       if Error /= None then return; end if;
       R.Persons := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Persons;

    procedure Parse_Clearance
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Clearance_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then Real_Bits in 168 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
       Width : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Linkage := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       --  Short 168-bit form carries a truncated portname; dest/lon/lat
       --  are only present when Real_Bits >= 318 (gpsd gate).
       if Real_Bits >= 238 then
          Width := 20;
       else
          Width := (Real_Bits - Cur.Pos) / 6;
       end if;
       pragma Assert (Width <= 20);
       pragma Assert (Width * 6 <= Real_Bits - Cur.Pos);
       Get_Text_Field (Buf, Cur, Real_Bits, Width, R.Portname, Last, Error);
       if Error /= None then return; end if;
       R.Port_Len := Last;
       if Real_Bits >= 318 then
          Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Dest, Last, Error);
          if Error /= None then return; end if;
          R.Dest_Len := Last;
          Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
          if Error /= None then return; end if;
          R.Lon := To_Signed (V, 25);
          Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
          if Error /= None then return; end if;
          R.Lat := To_Signed (V, 24);
       end if;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Clearance;

    procedure Parse_Berthing
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Berthing_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then Real_Bits in 360 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       B : Boolean := False;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Linkage := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Berth_Length := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Berth_Depth := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Position := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Available := B;
       for I in R.Services'Range loop
          pragma Loop_Invariant (Cur.Pos <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = Cur.Total_Bits'Loop_Entry);
          pragma Loop_Invariant
            (Cur.Pos = 139
             + 2 * (Berth_Service'Pos (I)
                    - Berth_Service'Pos (Berth_Service'First)));
          Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
          if Error /= None then return; end if;
          R.Services (I) := V;
       end loop;
       pragma Assert (Cur.Pos = 191);
       Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Berth_Name, Last, Error);
       if Error /= None then return; end if;
       R.Berth_Len := Last;
       pragma Assert (Cur.Pos = 311);
       Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
       if Error /= None then return; end if;
       R.Berth_Lon := To_Signed (V, 25);
       Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
       if Error /= None then return; end if;
       R.Berth_Lat := To_Signed (V, 24);
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Berthing;

    procedure Parse_Eta
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Eta_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then Real_Bits in 243 .. 248
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_Text_Field (Buf, Cur, Real_Bits, 2, R.Country, Last, Error);
       if Error /= None then return; end if;
       R.Country_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 3, R.Locode, Last, Error);
       if Error /= None then return; end if;
       R.Locode_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Section, Last, Error);
       if Error /= None then return; end if;
       R.Section_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Terminal, Last, Error);
       if Error /= None then return; end if;
       R.Terminal_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Hectometre, Last, Error);
       if Error /= None then return; end if;
       R.Hecto_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Tugs := V;
       Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
       if Error /= None then return; end if;
       R.Airdraught := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Eta;

    procedure Parse_Rta
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Rta_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then Real_Bits in 230 .. 232
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_Text_Field (Buf, Cur, Real_Bits, 2, R.Country, Last, Error);
       if Error /= None then return; end if;
       R.Country_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 3, R.Locode, Last, Error);
       if Error /= None then return; end if;
       R.Locode_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Section, Last, Error);
       if Error /= None then return; end if;
       R.Section_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Terminal, Last, Error);
       if Error /= None then return; end if;
       R.Terminal_Len := Last;
       Get_Text_Field (Buf, Cur, Real_Bits, 5, R.Hectometre, Last, Error);
       if Error /= None then return; end if;
       R.Hecto_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Status := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Rta;

    procedure Parse_Persons200
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Persons200_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then Real_Bits = 168
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Crew := V;
       Get_32 (Buf, Cur, Real_Bits, 13, V, Error);
       if Error /= None then return; end if;
       R.Passengers := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Personnel := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Persons200;

    procedure Parse_AtonMon
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out AtonMon_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 88
        and then Real_Bits = 136
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       B : Boolean := False;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Ana_Int := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Ana_Ext1 := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Ana_Ext2 := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Racon := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Light := V;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Alarm := B;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Stat_Ext := V;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Off_Pos := B;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_AtonMon;

    procedure Parse_Met
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Met_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits in 346 .. 352
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
       if Error /= None then return; end if;
       R.Lat := To_Signed (V, 24);
       Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
       if Error /= None then return; end if;
       R.Lon := To_Signed (V, 25);
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Wind_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Wind_Gust := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Wind_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Gust_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
       if Error /= None then return; end if;
       R.Air_Temp := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Humidity := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Dew_Point := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Pressure := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Press_Trend := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Visibility := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Water_Level := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Level_Trend := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.C_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.C_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.C_Speed_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.C_Dir_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.C_Depth_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.C_Speed_3 := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.C_Dir_3 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.C_Depth_3 := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Wave_Height := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Wave_Period := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Wave_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Swell_Height := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Swell_Period := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Swell_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Sea_State := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Water_Temp := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Precip_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Salinity := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Ice := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Met;

    procedure Parse_Signal
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Signal_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits in 258 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Linkage := V;
       Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Station, Last, Error);
       if Error /= None then return; end if;
       R.Station_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
       if Error /= None then return; end if;
       R.Lon := To_Signed (V, 25);
       Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
       if Error /= None then return; end if;
       R.Lat := To_Signed (V, 24);
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Status := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Signal := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Nextsignal := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Signal;

    procedure Parse_Met31
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Met31_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits = 368
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       B : Boolean := False;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
       if Error /= None then return; end if;
       R.Lon := To_Signed (V, 25);
       Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
       if Error /= None then return; end if;
       R.Lat := To_Signed (V, 24);
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Accuracy := B;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Wind_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Wind_Gust := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Wind_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Gust_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
       if Error /= None then return; end if;
       R.Air_Temp := To_Signed (V, 11);
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Humidity := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Dew_Point := To_Signed (V, 10);
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Pressure := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Press_Trend := V;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Vis_Greater := B;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Visibility := V;
       Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
       if Error /= None then return; end if;
       R.Water_Level := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Level_Trend := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.C_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.C_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.C_Speed_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.C_Dir_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.C_Depth_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.C_Speed_3 := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.C_Dir_3 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.C_Depth_3 := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Wave_Height := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Wave_Period := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Wave_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Swell_Height := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Swell_Period := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Swell_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Sea_State := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Water_Temp := To_Signed (V, 10);
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Precip_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Salinity := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Ice := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Met31;

    procedure Parse_Static200
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Static200_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits in 168 .. 424
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       B : Boolean := False;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_Text_Field (Buf, Cur, Real_Bits, 8, R.Vin, Last, Error);
       if Error /= None then return; end if;
       R.Vin_Len := Last;
       Get_32 (Buf, Cur, Real_Bits, 13, V, Error);
       if Error /= None then return; end if;
       R.Length := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Beam := V;
       Get_32 (Buf, Cur, Real_Bits, 14, V, Error);
       if Error /= None then return; end if;
       R.Ship_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Hazard := V;
       Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
       if Error /= None then return; end if;
       R.Draught := V;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Loaded := V;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Speed_Q := B;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Course_Q := B;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       R.Heading_Q := B;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Static200;

    procedure Parse_Emma
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Emma_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits = 256
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Start_Year := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Start_Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Start_Day := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.End_Year := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.End_Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.End_Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Start_Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Start_Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.End_Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.End_Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
       if Error /= None then return; end if;
       R.Start_Lon := To_Signed (V, 28);
       Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
       if Error /= None then return; end if;
       R.Start_Lat := To_Signed (V, 27);
       Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
       if Error /= None then return; end if;
       R.End_Lon := To_Signed (V, 28);
       Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
       if Error /= None then return; end if;
       R.End_Lat := To_Signed (V, 27);
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Etype := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Min := To_Sign_Mag (V);
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Max := To_Sign_Mag (V);
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Intensity := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Wind := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Emma;

    procedure Parse_Water
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Water_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits = 168
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_Text_Field (Buf, Cur, Real_Bits, 2, R.Country, Last, Error);
       if Error /= None then return; end if;
       R.Country_Len := Last;
       R.Ngauges := 4;
       for I in R.Gauges'Range loop
          pragma Loop_Invariant (Cur.Pos <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = Cur.Total_Bits'Loop_Entry);
          Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
          if Error /= None then return; end if;
          R.Gauges (I).Id := V;
          Get_32 (Buf, Cur, Real_Bits, 14, V, Error);
          if Error /= None then return; end if;
          R.Gauges (I).Level := To_Signed (V, 14);
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Water;

    procedure Parse_Signal40
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Signal40_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Cur.Pos = 56
        and then Real_Bits = 168
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
       if Error /= None then return; end if;
       R.Lon := To_Signed (V, 28);
       Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
       if Error /= None then return; end if;
       R.Lat := To_Signed (V, 27);
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Form := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Facing := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Direction := V;
       Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
       if Error /= None then return; end if;
       R.Status := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Signal40;

    --  v0.3.0 DAC/FID-structured subtype parsers (IMO289 variable
    --  layouts plus the remaining IMO236 forms). Each parses the data
    --  region of an envelope (Pos = 88 for type 6, Pos = 56 for type 8)
    --  and consumes through Real_Bits (trailing spare included). The
    --  preconditions require every decoded element in full, so malformed
    --  (short) frames stay envelope-only instead of yielding partial
    --  records. Raw values only, no validation.

    procedure Parse_Tidal14
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Tidal_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 88
        and then Real_Bits in 190 .. 376
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       N : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       N := Natural ((Real_Bits - 97) / 93);
       if N > 3 then
          N := 3;
       end if;
       pragma Assert (N >= 1);
       pragma Assert (Bit_Count (N) * 93 <= Real_Bits - 97);
       R.Count := N;
       for I in 1 .. N loop
          pragma Loop_Invariant (Cur.Pos = 97 + Bit_Count ((I - 1) * 93));
          pragma Loop_Invariant (Cur.Pos + 93 <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
          Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Lat := To_Signed (V, 27);
          Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Lon := To_Signed (V, 28);
          Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
          if Error /= None then return; end if;
          R.Points (I).From_Hour := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Points (I).From_Minute := V;
          Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
          if Error /= None then return; end if;
          R.Points (I).To_Hour := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Points (I).To_Minute := V;
          Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Direction := V;
          Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Speed := V;
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Tidal14;

    procedure Parse_Tidal289
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Tidal_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 88
        and then Real_Bits in 185 .. 362
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       N : Natural := 0;
    begin
       R := (others => <>);
       R.Imo289 := True;
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       N := Natural ((Real_Bits - 97) / 88);
       if N > 3 then
          N := 3;
       end if;
       pragma Assert (N >= 1);
       pragma Assert (Bit_Count (N) * 88 <= Real_Bits - 97);
       R.Count := N;
       for I in 1 .. N loop
          pragma Loop_Invariant (Cur.Pos = 97 + Bit_Count ((I - 1) * 88));
          pragma Loop_Invariant (Cur.Pos + 88 <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
          Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Lon := To_Signed (V, 25);
          Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Lat := To_Signed (V, 24);
          Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
          if Error /= None then return; end if;
          R.Points (I).From_Hour := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Points (I).From_Minute := V;
          Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
          if Error /= None then return; end if;
          R.Points (I).To_Hour := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Points (I).To_Minute := V;
          Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Direction := V;
          Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
          if Error /= None then return; end if;
          R.Points (I).Speed := V;
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Tidal289;

    procedure Parse_Subarea
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Subarea_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos + 87 <= Real_Bits
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then
           Cur.Pos = Cur.Pos'Old + 87
           and then Cur.Total_Bits = Cur.Total_Bits'Old)
    is
       V : Unsigned_32 := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Shape := V;
       case V is
          when 0 | 1 | 2 =>
             Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
             if Error /= None then return; end if;
             R.Scale := V;
             Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
             if Error /= None then return; end if;
             R.Lon := To_Signed (V, 25);
             Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
             if Error /= None then return; end if;
             R.Lat := To_Signed (V, 24);
             Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
             if Error /= None then return; end if;
             R.Precision := V;
             case R.Shape is
                when 0 =>
                   Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
                   if Error /= None then return; end if;
                   R.Radius := V;
                   Skip_Bits (Buf, Cur, Real_Bits, 18, Error);
                when 1 =>
                   Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
                   if Error /= None then return; end if;
                   R.East := V;
                   Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
                   if Error /= None then return; end if;
                   R.North := V;
                   Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
                   if Error /= None then return; end if;
                   R.Orientation := V;
                   Skip_Bits (Buf, Cur, Real_Bits, 5, Error);
                when others =>
                   Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
                   if Error /= None then return; end if;
                   R.Radius := V;
                   Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
                   if Error /= None then return; end if;
                   R.Left_Bound := V;
                   Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
                   if Error /= None then return; end if;
                   R.Right_Bound := V;
             end case;
          when 3 | 4 =>
             Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
             if Error /= None then return; end if;
             R.Scale := V;
             for J in 1 .. 4 loop
                pragma Loop_Invariant
                  (Cur.Pos = Cur.Pos'Loop_Entry + Bit_Count ((J - 1) * 20));
                pragma Loop_Invariant (Cur.Pos + 20 <= Real_Bits);
                pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
                Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
                if Error /= None then return; end if;
                R.Bearings (J) := V;
                Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
                if Error /= None then return; end if;
                R.Distances (J) := V;
             end loop;
             Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
          when 5 =>
             Get_Text_Field
               (Buf, Cur, Real_Bits, 14, R.Text, Last, Error);
             if Error /= None then return; end if;
             R.Text_Len := Last;
          when others =>
             Skip_Bits (Buf, Cur, Real_Bits, 84, Error);
       end case;
    end Parse_Subarea;

    procedure Parse_Area
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       Base      : Bit_Count;
       R         : out Area_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = Base
        and then (Base = 56 or else Base = 88)
        and then Real_Bits >= Base + 55 + 87
        and then Real_Bits <= 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       N : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Linkage := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Notice := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 18, V, Error);
       if Error /= None then return; end if;
       R.Duration := V;
       N := Natural ((Real_Bits - Base - 55) / 87);
       if N > Max_Subareas then
          N := Max_Subareas;
       end if;
       pragma Assert (N >= 1);
       pragma Assert (Bit_Count (N) * 87 <= Real_Bits - Base - 55);
       R.Count := N;
       for I in 1 .. N loop
          pragma Loop_Invariant
            (Cur.Pos = Base + 55 + Bit_Count ((I - 1) * 87));
          pragma Loop_Invariant (Cur.Pos + 87 <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
          Parse_Subarea (Buf, Cur, Real_Bits, R.Subareas (I), Error);
          if Error /= None then return; end if;
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Area;

    procedure Parse_Dci289
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Dci289_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 88
        and then Real_Bits in 117 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       N : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Unit := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Amount := V;
       N := Natural ((Real_Bits - 100) / 17);
       if N > 28 then
          N := 28;
       end if;
       pragma Assert (N >= 1);
       pragma Assert (Bit_Count (N) * 17 <= Real_Bits - 100);
       R.Count := N;
       for I in 1 .. N loop
          pragma Loop_Invariant (Cur.Pos = 100 + Bit_Count ((I - 1) * 17));
          pragma Loop_Invariant (Cur.Pos + 17 <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
          Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
          if Error /= None then return; end if;
          R.Cargos (I).Code := V;
          Get_32 (Buf, Cur, Real_Bits, 13, V, Error);
          if Error /= None then return; end if;
          R.Cargos (I).Subtype_Code := V;
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Dci289;

    procedure Parse_Route
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Route_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 88
        and then Real_Bits in 204 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       N : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Linkage := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Sender := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Route_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 18, V, Error);
       if Error /= None then return; end if;
       R.Duration := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Waycount := V;
       N := Natural ((Real_Bits - 149) / 55);
       if N > 16 then
          N := 16;
       end if;
       pragma Assert (N >= 1);
       pragma Assert (Bit_Count (N) * 55 <= Real_Bits - 149);
       R.Count := N;
       for I in 1 .. N loop
          pragma Loop_Invariant (Cur.Pos = 149 + Bit_Count ((I - 1) * 55));
          pragma Loop_Invariant (Cur.Pos + 55 <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
          Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
          if Error /= None then return; end if;
          R.Waypoints (I).Lon := To_Signed (V, 28);
          Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
          if Error /= None then return; end if;
          R.Waypoints (I).Lat := To_Signed (V, 27);
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Route;

    procedure Parse_Text6
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Text6_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 88
        and then Real_Bits in 104 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       Chars : Natural := 0;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Linkage := V;
       Chars := Natural ((Real_Bits - 98) / 6);
       if Chars > 155 then
          Chars := 155;
       end if;
       pragma Assert (Chars >= 1);
       pragma Assert (Bit_Count (Chars) * 6 <= Real_Bits - 98);
       Get_Text_Field (Buf, Cur, Real_Bits, Chars, R.Text, Last, Error);
       if Error /= None then return; end if;
       R.Text_Len := Last;
       Skip_Bits (Buf, Cur, Real_Bits, Natural (Real_Bits - Cur.Pos), Error);
    end Parse_Text6;

    procedure Parse_Ext_Static
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Ext_Static_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 56
        and then Real_Bits in 67 .. 72
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
       if Error /= None then return; end if;
       R.Airdraught := V;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Ext_Static;

    procedure Parse_Target
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Target_Entry;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos + 122 <= Real_Bits
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then
           Cur.Pos = Cur.Pos'Old + 122
           and then Cur.Total_Bits = Cur.Total_Bits'Old)
    is
       V : Unsigned_32 := 0;
       W : Unsigned_64 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Id_Type := V;
       Get_64 (Buf, Cur, Real_Bits, 42, W, Error);
       if Error /= None then return; end if;
       R.Id := W;
       Skip_Bits (Buf, Cur, Real_Bits, 4, Error);
       if Error /= None then return; end if;
       Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
       if Error /= None then return; end if;
       R.Lat := To_Signed (V, 24);
       Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
       if Error /= None then return; end if;
       R.Lon := To_Signed (V, 25);
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Course := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Second := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Speed := V;
    end Parse_Target;

    procedure Parse_Vts
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Vts_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 56
        and then Real_Bits in 178 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       N : Natural := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       N := Natural ((Real_Bits - 56) / 122);
       if N > 4 then
          N := 4;
       end if;
       pragma Assert (N >= 1);
       pragma Assert (Bit_Count (N) * 122 <= Real_Bits - 56);
       R.Count := N;
       for I in 1 .. N loop
          pragma Loop_Invariant (Cur.Pos = 56 + Bit_Count ((I - 1) * 122));
          pragma Loop_Invariant (Cur.Pos + 122 <= Real_Bits);
          pragma Loop_Invariant (Cur.Total_Bits = 419 * 8);
          Parse_Target (Buf, Cur, Real_Bits, R.Targets (I), Error);
          if Error /= None then return; end if;
       end loop;
       Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
    end Parse_Vts;

    procedure Parse_Wx
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Wx_Fields;
       Wmo       : out Boolean;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 56
        and then Real_Bits = 360
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None and then not Wmo then Cur.Pos = Real_Bits)
        and then (if Error = None and then Wmo then Cur.Pos = 57)
        and then (if Error = None then
                    Cur.Total_Bits = Cur.Total_Bits'Old)
    is
       V : Unsigned_32 := 0;
       B : Boolean := False;
       Last : Natural := 0;
    begin
       R := (others => <>);
       Wmo := False;
       Error := Truncated;
       Get_Bool (Buf, Cur, Real_Bits, B, Error);
       if Error /= None then return; end if;
       Wmo := B;
       if not B then
          Get_Text_Field
            (Buf, Cur, Real_Bits, 20, R.Location, Last, Error);
          if Error /= None then return; end if;
          R.Location_Len := Last;
          Get_32 (Buf, Cur, Real_Bits, 25, V, Error);
          if Error /= None then return; end if;
          R.Lon := To_Signed (V, 25);
          Get_32 (Buf, Cur, Real_Bits, 24, V, Error);
          if Error /= None then return; end if;
          R.Lat := To_Signed (V, 24);
          Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
          if Error /= None then return; end if;
          R.Day := V;
          Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
          if Error /= None then return; end if;
          R.Hour := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Minute := V;
          Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
          if Error /= None then return; end if;
          R.Weather := V;
          Get_Bool (Buf, Cur, Real_Bits, B, Error);
          if Error /= None then return; end if;
          R.Vis_Limit := B;
          Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
          if Error /= None then return; end if;
          R.Visibility := V;
          Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
          if Error /= None then return; end if;
          R.Humidity := V;
          Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
          if Error /= None then return; end if;
          R.Wind_Speed := V;
          Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
          if Error /= None then return; end if;
          R.Wind_Dir := V;
          Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
          if Error /= None then return; end if;
          R.Pressure := V;
          Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
          if Error /= None then return; end if;
          R.Press_Trend := V;
          Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
          if Error /= None then return; end if;
          R.Air_Temp := V;
          Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
          if Error /= None then return; end if;
          R.Water_Temp := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Wave_Period := V;
          Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
          if Error /= None then return; end if;
          R.Wave_Height := V;
          Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
          if Error /= None then return; end if;
          R.Wave_Dir := V;
          Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
          if Error /= None then return; end if;
          R.Swell_Height := V;
          Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
          if Error /= None then return; end if;
          R.Swell_Dir := V;
          Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
          if Error /= None then return; end if;
          R.Swell_Period := V;
          Skip_Bits (Buf, Cur, Real_Bits, 3, Error);
       end if;
    end Parse_Wx;

    procedure Parse_Wx_Wmo
      (Buf       : Byte_Array;
       Cur       : in out Cursor.Cursor;
       Real_Bits : Bit_Count;
       R         : out Wx_Wmo_Fields;
       Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 57
        and then Real_Bits = 360
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then
           Cur.Pos = Real_Bits
           and then Cur.Total_Bits = Cur.Total_Bits'Old)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 16, V, Error);
       if Error /= None then return; end if;
       R.Lon := To_Signed (V, 16);
       Get_32 (Buf, Cur, Real_Bits, 15, V, Error);
       if Error /= None then return; end if;
       R.Lat := To_Signed (V, 15);
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Month := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Day := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Hour := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Minute := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Course := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Heading := V;
       Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
       if Error /= None then return; end if;
       R.Pressure := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Press_Delta := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Press_Trend := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.True_Wind_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.True_Wind_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Rel_Wind_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Rel_Wind_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
       if Error /= None then return; end if;
       R.Max_Gust_Speed := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Max_Gust_Dir := V;
       Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
       if Error /= None then return; end if;
       R.Air_Temp := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Humidity := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Sea_Temp := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Visibility := V;
       Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
       if Error /= None then return; end if;
       R.Weather := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Past_Weather_1 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Past_Weather_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Total_Cloud := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Low_Cloud_Amount := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Low_Cloud_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Mid_Cloud_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.High_Cloud_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Cloud_Base := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Wave_Period := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Wave_Height := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Swell_Dir_1 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Swell_Period_1 := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Swell_Height_1 := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Swell_Dir_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Swell_Period_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
       if Error /= None then return; end if;
       R.Swell_Height_2 := V;
       Get_32 (Buf, Cur, Real_Bits, 7, V, Error);
       if Error /= None then return; end if;
       R.Ice_Deposit := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Ice_Rate := V;
       Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
       if Error /= None then return; end if;
       R.Ice_Cause := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Sea_Ice := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Ice_Type := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Ice_State := V;
       Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
       if Error /= None then return; end if;
       R.Ice_Develop := V;
       Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
       if Error /= None then return; end if;
       R.Ice_Bearing := V;
       pragma Assert (Cur.Pos = Real_Bits);
    end Parse_Wx_Wmo;

    --  Envelope dispatchers. Fail-silent: sub-parse failure (impossible
    --  by length, but defensive) leaves Structured False and Error None.

    procedure Dispatch_B6
      (Buf       : Byte_Array;
       Real_Bits : Bit_Count;
       R         : in out Addr_Bin_Fields)
    with
      Pre => Buf'Length = 419
        and then Real_Bits in 88 .. 1_008
    is
       Sub : Cursor.Cursor := Cursor.First (419);
       Sub_Error : Error_Kind := Truncated;
    begin
       R.Structured := False;
       Skip_Bits (Buf, Sub, Real_Bits, 88, Sub_Error);
       if Sub_Error /= None then return; end if;
        if R.Dac = 1 and then R.Fid = 12
          and then (Real_Bits = 144 or else Real_Bits = 360)
        then
          declare
             D : Dci_Fields;
          begin
             Parse_Dci (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Dci, Dci => D);
             end if;
          end;
        elsif R.Dac = 1 and then R.Fid = 16
          and then (Real_Bits = 104 or else Real_Bits = 289)
        then
          declare
             D : Persons_Fields;
          begin
             Parse_Persons (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Persons, Persons => D);
             end if;
          end;
        elsif R.Dac = 1 and then R.Fid = 18 and then Real_Bits >= 168 then
          declare
             D : Clearance_Fields;
          begin
             Parse_Clearance (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Clearance, Clear => D);
             end if;
          end;
        elsif R.Dac = 1 and then R.Fid = 20 and then Real_Bits >= 360 then
          declare
             D : Berthing_Fields;
          begin
             Parse_Berthing (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Berthing, Berth => D);
             end if;
          end;
       elsif R.Dac = 200 and then R.Fid = 21
         and then Real_Bits >= 243 and then Real_Bits <= 248
       then
          declare
             D : Eta_Fields;
          begin
             Parse_Eta (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Eta, Eta => D);
             end if;
          end;
       elsif R.Dac = 200 and then R.Fid = 22
         and then Real_Bits >= 230 and then Real_Bits <= 232
       then
          declare
             D : Rta_Fields;
          begin
             Parse_Rta (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Rta, Rta => D);
             end if;
          end;
       elsif R.Dac = 200 and then R.Fid = 55 and then Real_Bits = 168 then
          declare
             D : Persons200_Fields;
          begin
             Parse_Persons200 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Persons200, P200 => D);
             end if;
          end;
       elsif (R.Dac = 235 or else R.Dac = 250) and then R.Fid = 10
         and then Real_Bits = 136
       then
          declare
             D : AtonMon_Fields;
          begin
             Parse_AtonMon (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Aton, Aton => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 14
         and then Real_Bits in 190 .. 376
       then
          declare
             D : Tidal_Fields;
          begin
             Parse_Tidal14 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Tidal, Tidal => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 23 and then Real_Bits >= 230 then
          declare
             D : Area_Fields;
          begin
             Parse_Area (Buf, Sub, Real_Bits, 88, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Area, Area => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 25 and then Real_Bits >= 117 then
          declare
             D : Dci289_Fields;
          begin
             Parse_Dci289 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Dci289, Dci289 => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 28 and then Real_Bits >= 204 then
          declare
             D : Route_Fields;
          begin
             Parse_Route (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Route, Route => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 30 and then Real_Bits >= 104 then
          declare
             D : Text6_Fields;
          begin
             Parse_Text6 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Text, Txt => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 32
         and then Real_Bits in 185 .. 362
       then
          declare
             D : Tidal_Fields;
          begin
             Parse_Tidal289 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub6_Tidal289, Tidal289 => D);
             end if;
          end;
       end if;
    end Dispatch_B6;

    procedure Dispatch_B8_Ext
      (Buf       : Byte_Array;
       Real_Bits : Bit_Count;
       R         : in out Bcast_Fields;
       Handled   : out Boolean)
    with
      Pre => Buf'Length = 419
        and then Real_Bits in 56 .. 1_008
    is
       Sub : Cursor.Cursor := Cursor.First (419);
       Sub_Error : Error_Kind := Truncated;
    begin
       Handled := False;
       Skip_Bits (Buf, Sub, Real_Bits, 56, Sub_Error);
       if Sub_Error /= None then return; end if;
       pragma Assert (Cursor.Buffer_Matches (Buf, Sub));
       if R.Dac = 1 and then R.Fid = 15
         and then Real_Bits in 67 .. 72
       then
          declare
             D : Ext_Static_Fields;
          begin
             Parse_Ext_Static (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_ExtStatic, Ext => D);
                Handled := True;
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 17 and then Real_Bits >= 178 then
          declare
             D : Vts_Fields;
          begin
             Parse_Vts (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Vts, Vts => D);
                Handled := True;
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 21 and then Real_Bits = 360 then
          declare
             D : Wx_Fields;
             E : Wx_Wmo_Fields;
             Wmo : Boolean := False;
          begin
             Parse_Wx (Buf, Sub, Real_Bits, D, Wmo, Sub_Error);
             if Sub_Error = None then
                if Wmo then
                   Parse_Wx_Wmo (Buf, Sub, Real_Bits, E, Sub_Error);
                   if Sub_Error = None then
                      R.Structured := True;
                      R.Detail := (Kind => Sub8_WeatherWmo, WxWmo => E);
                      Handled := True;
                   end if;
                else
                   R.Structured := True;
                   R.Detail := (Kind => Sub8_Weather, Wx => D);
                   Handled := True;
                end if;
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 22 and then Real_Bits >= 198 then
          declare
             D : Area_Fields;
          begin
             Parse_Area (Buf, Sub, Real_Bits, 56, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Area, Area8 => D);
                Handled := True;
             end if;
          end;
       end if;
    end Dispatch_B8_Ext;

    procedure Dispatch_B8
      (Buf       : Byte_Array;
       Real_Bits : Bit_Count;
       R         : in out Bcast_Fields)
    with
      Pre => Buf'Length = 419
        and then Real_Bits in 56 .. 1_008
    is
       Sub : Cursor.Cursor := Cursor.First (419);
       Sub_Error : Error_Kind := Truncated;
       Ext_Handled : Boolean := False;
    begin
       R.Structured := False;
       Dispatch_B8_Ext (Buf, Real_Bits, R, Ext_Handled);
       if Ext_Handled then
          return;
       end if;
       Skip_Bits (Buf, Sub, Real_Bits, 56, Sub_Error);
       if Sub_Error /= None then return; end if;
       pragma Assert (Cursor.Buffer_Matches (Buf, Sub));
       if R.Dac = 1 and then R.Fid = 11
         and then Real_Bits >= 346 and then Real_Bits <= 352
       then
          declare
             D : Met_Fields;
          begin
             Parse_Met (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Met, Met => D);
             end if;
          end;
        elsif R.Dac = 1 and then R.Fid = 19 and then Real_Bits >= 258 then
          declare
             D : Signal_Fields;
          begin
             Parse_Signal (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Signal, Sig => D);
             end if;
          end;
       elsif R.Dac = 1 and then R.Fid = 31 and then Real_Bits = 368 then
          declare
             D : Met31_Fields;
          begin
             Parse_Met31 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Met31, Met31 => D);
             end if;
          end;
        elsif R.Dac = 200 and then R.Fid = 10
          and then Real_Bits >= 168 and then Real_Bits <= 424
        then
          declare
             D : Static200_Fields;
          begin
             Parse_Static200 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None and then D.Hazard <= 5 then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Static200, St200 => D);
             end if;
          end;
       elsif R.Dac = 200 and then R.Fid = 23 and then Real_Bits = 256 then
          declare
             D : Emma_Fields;
          begin
             Parse_Emma (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Emma, Emma => D);
             end if;
          end;
       elsif R.Dac = 200 and then R.Fid = 24 and then Real_Bits = 168 then
          declare
             D : Water_Fields;
          begin
             Parse_Water (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Water, Water => D);
             end if;
          end;
       elsif R.Dac = 200 and then R.Fid = 40 and then Real_Bits = 168 then
          declare
             D : Signal40_Fields;
          begin
             Parse_Signal40 (Buf, Sub, Real_Bits, D, Sub_Error);
             if Sub_Error = None then
                R.Structured := True;
                R.Detail := (Kind => Sub8_Signal40, Sig40 => D);
             end if;
          end;
       end if;
    end Dispatch_B8;

    procedure Unpack
     (Payload   : String;
      Fill      : Natural;
      Buf       : out Message_Buffer;
      Real_Bits : out Natural;
      Error     : out Error_Kind)
   with
     Pre  => Payload'Length in 1 .. Max_Payload_Chars
       and then Fill <= 5,
     Post =>
       (if Error = None then
          Real_Bits = Payload'Length * 6 - Fill
          and then Real_Bits <= Max_Message_Bytes * 8)
   is
      Byte_Pos : Byte_Index := Buf'First;
      Used : Natural range 0 .. 8 := 0;
      Acc : Unsigned_8 := 0;
      V : Unsigned_8 := 0;
      Ok : Boolean := False;
   begin
      Buf := [others => 0];
      Real_Bits := 0;
      Error := Bad_Length;
      for K in Payload'Range loop
         pragma Loop_Invariant (Byte_Pos <= Buf'First + 418);
         pragma Loop_Invariant (
           (Byte_Pos - Buf'First) * 8 + Used =
             (K - Payload'First) * 6);
         Armor.Char_To_Sixbit (Payload (K), V, Ok);
         if not Ok then
            Error := Bad_Char;
            return;
         end if;
         declare
            Remaining : constant Natural := 8 - Used;
         begin
            if 6 <= Remaining then
               Acc := Acc or Shift_Left (V, Remaining - 6);
               Used := Used + 6;
               if Used = 8 then
                  if Byte_Pos > Buf'Last then
                     Error := Bad_Length;
                     return;
                  end if;
                  Buf (Byte_Pos) := Acc;
                  Byte_Pos := Byte_Pos + 1;
                  Used := 0;
                  Acc := 0;
               end if;
            else
               declare
                  Width : constant Natural := 6 - Remaining;
                  Top : constant Unsigned_8 :=
                    Shift_Right (V, Width);
                  Mask : constant Unsigned_8 :=
                    Shift_Left (Unsigned_8'(1), Width) - 1;
               begin
                  if Byte_Pos > Buf'Last then
                     Error := Bad_Length;
                     return;
                  end if;
                  Buf (Byte_Pos) := Acc or Top;
                  Byte_Pos := Byte_Pos + 1;
                  Acc := Shift_Left (V and Mask, 8 - Width);
                  Used := Width;
               end;
            end if;
         end;
      end loop;
      if Used > 0 then
         if Byte_Pos > Buf'Last then
            Error := Bad_Length;
            return;
         end if;
         Buf (Byte_Pos) := Acc;
      end if;
      Real_Bits := Payload'Length * 6 - Fill;
      Error := None;
   end Unpack;

   procedure Parse_Pos
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Position_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 163 .. 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Nav_Status := V;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Turn := To_Signed (V, 8);
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Speed := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 28);
      Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 27);
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Course := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.Heading := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Second := V;
      Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
      if Error /= None then return; end if;
      R.Maneuver := V;
      Skip_Bits (Buf, Cur, Real_Bits, 3, Error);
      if Error /= None then return; end if;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      if Real_Bits >= 168 then
         Get_32 (Buf, Cur, Real_Bits, 19, V, Error);
         if Error /= None then return; end if;
         R.Radio := V;
         R.Radio_Valid := True;
      else
         Get_32 (Buf, Cur, Real_Bits, Real_Bits - 149, V, Error);
         if Error /= None then return; end if;
         R.Radio := V;
         R.Radio_Valid := False;
      end if;
   end Parse_Pos;

   procedure Parse_Rep
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Report_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 14, V, Error);
      if Error /= None then return; end if;
      R.Year := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Month := V;
      Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
      if Error /= None then return; end if;
      R.Day := V;
      Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
      if Error /= None then return; end if;
      R.Hour := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Minute := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Second := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 28);
      Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 27);
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.EPFD := V;
      Skip_Bits (Buf, Cur, Real_Bits, 10, Error);
      if Error /= None then return; end if;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      Get_32 (Buf, Cur, Real_Bits, 19, V, Error);
      if Error /= None then return; end if;
      R.Radio := V;
   end Parse_Rep;

   procedure Parse_Voy
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Voyage_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then (Real_Bits = 422 or Real_Bits = 423 or Real_Bits = 424)
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
      Last : Natural := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
      if Error /= None then return; end if;
      R.Ais_Version := V;
      Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
      if Error /= None then return; end if;
      R.Imo := V;
      Get_Text_Field (Buf, Cur, Real_Bits, 7, R.Callsign, Last, Error);
      if Error /= None then return; end if;
      R.Call_Len := Last;
      Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Name, Last, Error);
      if Error /= None then return; end if;
      R.Name_Len := Last;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Ship_Type := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.To_Bow := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.To_Stern := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.To_Port := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.To_Stbd := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.EPFD := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Month := V;
      Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
      if Error /= None then return; end if;
      R.Day := V;
      Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
      if Error /= None then return; end if;
      R.Hour := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Minute := V;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Draught := V;
      Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Dest, Last, Error);
      if Error /= None then return; end if;
      R.Dest_Len := Last;
      if Real_Bits >= 423 then
         Get_Bool (Buf, Cur, Real_Bits, B, Error);
         if Error /= None then return; end if;
         R.DTE := B;
         R.DTE_Valid := True;
      end if;
      if Real_Bits >= 424 then
         Skip_Bits (Buf, Cur, Real_Bits, 1, Error);
         if Error /= None then return; end if;
      end if;
   end Parse_Voy;

   procedure Parse_Ack
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Ack_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then
         (Real_Bits = 72 or Real_Bits = 104 or Real_Bits = 136
          or Real_Bits = 168)
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      Count : Positive range 1 .. 4 := 1;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      if Real_Bits = 72 then
         Count := 1;
      elsif Real_Bits = 104 then
         Count := 2;
      elsif Real_Bits = 136 then
         Count := 3;
      else
         Count := 4;
      end if;
      R.Count := Count;
      declare
         Init_Pos : constant Bit_Count := Cur.Pos;
         Init_Total : constant Bit_Count := Cur.Total_Bits;
      begin
         for I in 1 .. Count loop
            pragma Loop_Invariant (I <= Count);
            pragma Loop_Invariant
              (Cur.Pos = Init_Pos + Bit_Count ((I - 1) * 32));
            pragma Loop_Invariant (Cur.Total_Bits = Init_Total);
            Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
            if Error /= None then return; end if;
            R.MMSI (I) := V;
            Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
            if Error /= None then return; end if;
            R.Seqno (I) := V;
         end loop;
      end;
   end Parse_Ack;

   procedure Parse_B6
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Addr_Bin_Fields;
      Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 38
        and then Real_Bits in 88 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
       B : Boolean := False;
    begin
       R := (others => <>);
       Error := Truncated;
       Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
       if Error /= None then return; end if;
       R.Seqno := V;
      Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
      if Error /= None then return; end if;
      R.Dest := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Retransmit := B;
      Skip_Bits (Buf, Cur, Real_Bits, 1, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Dac := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Fid := V;
      R.Data_Bits := Real_Bits - 88;
      Get_Data_Field (Buf, Cur, Real_Bits, R.Data_Bits, R.Data, Error);
      if Error /= None then return; end if;
      Dispatch_B6 (Buf, Real_Bits, R);
   end Parse_B6;

   procedure Parse_B8
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Bcast_Fields;
      Error     : out Error_Kind)
    with
      Pre  => Cursor.Buffer_Matches (Buf, Cur)
        and then Buf'Length = 419
        and then Cur.Pos = 38
        and then Real_Bits in 56 .. 1_008
        and then Real_Bits <= Cur.Total_Bits,
      Post =>
        (if Error = None then Cur.Pos = Real_Bits)
    is
       V : Unsigned_32 := 0;
    begin
       R := (others => <>);
       Error := Truncated;
       Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Dac := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Fid := V;
      R.Data_Bits := Real_Bits - 56;
      Get_Data_Field (Buf, Cur, Real_Bits, R.Data_Bits, R.Data, Error);
      if Error /= None then return; end if;
      Dispatch_B8 (Buf, Real_Bits, R);
   end Parse_B8;

   procedure Parse_Sar
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Sar_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Alt := V;
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Speed := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 28);
      Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 27);
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Course := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Second := V;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Regional := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.DTE := B;
      Skip_Bits (Buf, Cur, Real_Bits, 3, Error);
      if Error /= None then return; end if;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Assigned := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      Get_32 (Buf, Cur, Real_Bits, 20, V, Error);
      if Error /= None then return; end if;
      R.Radio := V;
   end Parse_Sar;

   procedure Parse_Inq
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Inquiry_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 72
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
      if Error /= None then return; end if;
      R.Dest := V;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
   end Parse_Inq;

   procedure Parse_S12
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Safety_Addr_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 72 .. 1_008
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
      Last : Natural := 0;
      Chars : Natural := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      if (Real_Bits - 72) mod 6 /= 0 then
         Error := Bad_Length;
         return;
      end if;
      Chars := (Real_Bits - 72) / 6;
      if Chars > 156 then
         Error := Bad_Length;
         return;
      end if;
      Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
      if Error /= None then return; end if;
      R.Seqno := V;
      Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
      if Error /= None then return; end if;
      R.Dest := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Retransmit := B;
      Skip_Bits (Buf, Cur, Real_Bits, 1, Error);
      if Error /= None then return; end if;
      Get_Text_Field (Buf, Cur, Real_Bits, Chars, R.Text, Last, Error);
      if Error /= None then return; end if;
      R.Text_Len := Last;
   end Parse_S12;

   procedure Parse_S14
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Safety_Bcast_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 40 .. 1_008
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      Last : Natural := 0;
      Chars : Natural := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      if (Real_Bits - 40) mod 6 /= 0 then
         Error := Bad_Length;
         return;
      end if;
      Chars := (Real_Bits - 40) / 6;
      if Chars > 161 then
         Error := Bad_Length;
         return;
      end if;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_Text_Field (Buf, Cur, Real_Bits, Chars, R.Text, Last, Error);
      if Error /= None then return; end if;
      R.Text_Len := Last;
   end Parse_S14;

   procedure Parse_Iq15
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Interrogation_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then
         (Real_Bits = 88 or Real_Bits = 110 or Real_Bits = 112
          or Real_Bits = 158 or Real_Bits = 160)
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
      if Error /= None then return; end if;
      R.Mmsi_1 := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Type_1_1 := V;
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Offset_1_1 := V;
      if Real_Bits >= 110 then
         Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
         if Error /= None then return; end if;
         Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
         if Error /= None then return; end if;
         R.Type_1_2 := V;
         Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
         if Error /= None then return; end if;
         R.Offset_1_2 := V;
         R.Has_1_2 := True;
         --  The 110-bit form carries a 2-bit spare here; the 112-bit
         --  form from the standard's design error carries 4.
         if Real_Bits = 112 then
            Skip_Bits (Buf, Cur, Real_Bits, 4, Error);
         else
            Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
         end if;
         if Error /= None then return; end if;
      end if;
      if Real_Bits >= 158 then
         Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
         if Error /= None then return; end if;
         R.Mmsi_2 := V;
         Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
         if Error /= None then return; end if;
         R.Type_2_1 := V;
         Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
         if Error /= None then return; end if;
         R.Offset_2_1 := V;
         R.Has_2 := True;
      end if;
      if Real_Bits >= 160 then
         Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
         if Error /= None then return; end if;
      end if;
   end Parse_Iq15;

   procedure Parse_Am16
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Assign_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then (Real_Bits = 96 or Real_Bits = 144)
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
      if Error /= None then return; end if;
      R.Mmsi_1 := V;
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Offset_1 := V;
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Incr_1 := V;
      if Real_Bits >= 144 then
         Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
         if Error /= None then return; end if;
         R.Mmsi_2 := V;
         Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
         if Error /= None then return; end if;
         R.Offset_2 := V;
         Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
         if Error /= None then return; end if;
         R.Incr_2 := V;
         R.Has_Second := True;
      else
         Skip_Bits (Buf, Cur, Real_Bits, 4, Error);
         if Error /= None then return; end if;
      end if;
   end Parse_Am16;

   procedure Parse_Dg17
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Gnss_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 80 .. 816
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 18, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 18);
      Get_32 (Buf, Cur, Real_Bits, 17, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 17);
      Skip_Bits (Buf, Cur, Real_Bits, 5, Error);
      if Error /= None then return; end if;
      R.Data_Bits := Real_Bits - 80;
      Get_Data_Field (Buf, Cur, Real_Bits, R.Data_Bits, R.Data, Error);
      if Error /= None then return; end if;
   end Parse_Dg17;

   procedure Parse_B18
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Class_B_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Reserved := V;
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Speed := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 28);
      Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 27);
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Course := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.Heading := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Second := V;
      Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
      if Error /= None then return; end if;
      R.Regional := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.CS := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Display := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.DSC := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Band := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Msg22 := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Assigned := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      Get_32 (Buf, Cur, Real_Bits, 20, V, Error);
      if Error /= None then return; end if;
      R.Radio := V;
   end Parse_B18;

   procedure Parse_B19
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Class_B_Ext_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 312
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
      Last : Natural := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Reserved := V;
      Get_32 (Buf, Cur, Real_Bits, 10, V, Error);
      if Error /= None then return; end if;
      R.Speed := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 28);
      Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 27);
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Course := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.Heading := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Second := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Regional := V;
      Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Name, Last, Error);
      if Error /= None then return; end if;
      R.Name_Len := Last;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Ship_Type := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.To_Bow := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.To_Stern := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.To_Port := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.To_Stbd := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.EPFD := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.DTE := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Assigned := B;
      Skip_Bits (Buf, Cur, Real_Bits, 4, Error);
      if Error /= None then return; end if;
   end Parse_B19;

   procedure Parse_Lm20
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Link_Mgmt_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then
         (Real_Bits = 72 or Real_Bits = 102 or Real_Bits = 132
          or Real_Bits = 160)
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      Count : Positive range 1 .. 4 := 1;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      if Real_Bits = 72 then
         Count := 1;
      elsif Real_Bits = 102 then
         Count := 2;
      elsif Real_Bits = 132 then
         Count := 3;
      else
         Count := 4;
      end if;
      R.Count := Count;
      declare
         Init_Pos : constant Bit_Count := Cur.Pos;
         Init_Total : constant Bit_Count := Cur.Total_Bits;
      begin
         for I in 1 .. Count loop
            pragma Loop_Invariant (I <= Count);
            pragma Loop_Invariant
              (Cur.Pos = Init_Pos + Bit_Count ((I - 1) * 30));
            pragma Loop_Invariant (Cur.Total_Bits = Init_Total);
            Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
            if Error /= None then return; end if;
            R.Stations (I).Offset := V;
            Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
            if Error /= None then return; end if;
            R.Stations (I).Number := V;
            Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
            if Error /= None then return; end if;
            R.Stations (I).Timeout := V;
            Get_32 (Buf, Cur, Real_Bits, 11, V, Error);
            if Error /= None then return; end if;
            R.Stations (I).Increment := V;
         end loop;
      end;
      --  One to three reservations leave a 2-bit trailing spare.
      Skip_Bits (Buf, Cur, Real_Bits, Real_Bits - Cur.Pos, Error);
      if Error /= None then return; end if;
   end Parse_Lm20;

   procedure Parse_At21
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Aton_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 272 .. 368
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
      Raw_Name : Aton_Name_String := [others => ' '];
      Stored : Natural range 0 .. 36 := 0;
      Saw_At : Boolean := False;
      Raw : Unsigned_32 := 0;
      N : Natural := 0;
      Ext : Natural := 0;
      Init_Pos : constant Bit_Count := Cur.Pos;
      Init_Total : constant Bit_Count := Cur.Total_Bits;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 5, V, Error);
      if Error /= None then return; end if;
      R.Aid_Type := V;
      --  Name is read raw (gpsd-compatible): storage stops at the
      --  first '@', trailing spaces trim after the extension appends.
      for I in 1 .. 20 loop
         pragma Loop_Invariant (Stored <= (I - 1));
         pragma Loop_Invariant
           (Cur.Pos = Init_Pos + 5 + Bit_Count ((I - 1) * 6));
         pragma Loop_Invariant (Cur.Pos <= Real_Bits);
         pragma Loop_Invariant (Cur.Total_Bits = Init_Total);
         pragma Loop_Invariant (Cursor.Buffer_Matches (Buf, Cur));
         Get_32 (Buf, Cur, Real_Bits, 6, Raw, Error);
         if Error /= None then return; end if;
         N := Natural (Raw mod 64);
         if Text.To_Char (N) = '@' then
            Saw_At := True;
         elsif not Saw_At then
            Raw_Name (Stored + 1) := Text.To_Char (N);
            Stored := Stored + 1;
         end if;
      end loop;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_32 (Buf, Cur, Real_Bits, 28, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 28);
      Get_32 (Buf, Cur, Real_Bits, 27, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 27);
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.To_Bow := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.To_Stern := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.To_Port := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.To_Stbd := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.EPFD := V;
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Second := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Off_Position := B;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Regional := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Virtual := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Assigned := B;
      Skip_Bits (Buf, Cur, Real_Bits, 1, Error);
      if Error /= None then return; end if;
      if Real_Bits > 272 then
         if (Real_Bits - 272) mod 6 /= 0 then
            Error := Bad_Length;
            return;
         end if;
         Ext := (Real_Bits - 272) / 6;
         if 20 + Ext > 36 then
            Error := Bad_Length;
            return;
         end if;
         if Saw_At then
            --  Terminator inside the base name contradicts an extension.
            Error := Bad_Length;
            return;
         end if;
         for I in 1 .. Ext loop
            pragma Loop_Invariant (Stored <= 20 + I - 1);
            pragma Loop_Invariant (Cur.Pos = 272 + Bit_Count ((I - 1) * 6));
            pragma Loop_Invariant (Cur.Pos <= Real_Bits);
            pragma Loop_Invariant (Cur.Total_Bits = Init_Total);
            pragma Loop_Invariant (Cursor.Buffer_Matches (Buf, Cur));
            Get_32 (Buf, Cur, Real_Bits, 6, Raw, Error);
            if Error /= None then return; end if;
            N := Natural (Raw mod 64);
            if Text.To_Char (N) = '@' then
               Saw_At := True;
            elsif not Saw_At then
               Raw_Name (Stored + 1) := Text.To_Char (N);
               Stored := Stored + 1;
            end if;
         end loop;
      end if;
      while Stored > 0 and then Raw_Name (Stored) = ' ' loop
         pragma Loop_Variant (Decreases => Stored);
         pragma Loop_Invariant (Stored <= 36);
         Stored := Stored - 1;
      end loop;
      R.Name (1 .. Stored) := Raw_Name (1 .. Stored);
      R.Name_Len := Stored;
   end Parse_At21;

   procedure Parse_Ch22
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Channel_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      Region : Bin_Data_Buffer := [others => 0];
      Sub : Cursor.Cursor := Cursor.First (128);
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Chan_A := V;
      Get_32 (Buf, Cur, Real_Bits, 12, V, Error);
      if Error /= None then return; end if;
      R.Chan_B := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.TxRx := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Power := B;
      --  The addressed flag sits after the 70-bit region, so the region
      --  is buffered and decoded on a sub-cursor once the flag is known.
      Get_Data_Field (Buf, Cur, Real_Bits, 70, Region, Error);
      if Error /= None then return; end if;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Addressed := B;
      if not R.Addressed then
         Get_32 (Region, Sub, 70, 18, V, Error);
         if Error /= None then return; end if;
         R.Ne_Lon := To_Signed (V, 18);
         Get_32 (Region, Sub, 70, 17, V, Error);
         if Error /= None then return; end if;
         R.Ne_Lat := To_Signed (V, 17);
         Get_32 (Region, Sub, 70, 18, V, Error);
         if Error /= None then return; end if;
         R.Sw_Lon := To_Signed (V, 18);
         Get_32 (Region, Sub, 70, 17, V, Error);
         if Error /= None then return; end if;
         R.Sw_Lat := To_Signed (V, 17);
      else
         Get_32 (Region, Sub, 70, 30, V, Error);
         if Error /= None then return; end if;
         R.Dest_1 := V;
         Skip_Bits (Region, Sub, 70, 5, Error);
         if Error /= None then return; end if;
         Get_32 (Region, Sub, 70, 30, V, Error);
         if Error /= None then return; end if;
         R.Dest_2 := V;
         Skip_Bits (Region, Sub, 70, 5, Error);
         if Error /= None then return; end if;
      end if;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Band_A := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Band_B := B;
      Get_32 (Buf, Cur, Real_Bits, 3, V, Error);
      if Error /= None then return; end if;
      R.Zone_Size := V;
      Skip_Bits (Buf, Cur, Real_Bits, 23, Error);
      if Error /= None then return; end if;
   end Parse_Ch22;

   procedure Parse_Gr23
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Group_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits = 160
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
   begin
      R := (others => <>);
      Error := Truncated;
      Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 18, V, Error);
      if Error /= None then return; end if;
      R.Ne_Lon := To_Signed (V, 18);
      Get_32 (Buf, Cur, Real_Bits, 17, V, Error);
      if Error /= None then return; end if;
      R.Ne_Lat := To_Signed (V, 17);
      Get_32 (Buf, Cur, Real_Bits, 18, V, Error);
      if Error /= None then return; end if;
      R.Sw_Lon := To_Signed (V, 18);
      Get_32 (Buf, Cur, Real_Bits, 17, V, Error);
      if Error /= None then return; end if;
      R.Sw_Lat := To_Signed (V, 17);
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Station_Type := V;
      Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
      if Error /= None then return; end if;
      R.Ship_Type := V;
      Skip_Bits (Buf, Cur, Real_Bits, 22, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 2, V, Error);
      if Error /= None then return; end if;
      R.TxRx := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Interval := V;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Quiet := V;
      Skip_Bits (Buf, Cur, Real_Bits, 6, Error);
      if Error /= None then return; end if;
   end Parse_Gr23;

   procedure Parse_St24
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      Msg_Mmsi  : Unsigned_32;
      R         : out Static_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 160 .. 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      Last : Natural := 0;
      Part_No : Unsigned_32 := 0;
      Raw : Unsigned_32 := 0;
      N : Natural := 0;
      Vals : array (Natural range 0 .. 6) of Natural := [others => 0];
   begin
      R := (others => <>);
      Error := Truncated;
      Get_32 (Buf, Cur, Real_Bits, 2, Part_No, Error);
      if Error /= None then return; end if;
      if Part_No = 0 then
         if Real_Bits /= 160 and then Real_Bits /= 168 then
            Error := Bad_Length;
            return;
         end if;
         R.Part := Part_A;
         Get_Text_Field (Buf, Cur, Real_Bits, 20, R.Name, Last, Error);
         if Error /= None then return; end if;
         R.Name_Len := Last;
         if Real_Bits = 168 then
            Skip_Bits (Buf, Cur, Real_Bits, 8, Error);
            if Error /= None then return; end if;
         end if;
      elsif Part_No = 1 then
         if Real_Bits /= 168 then
            Error := Bad_Length;
            return;
         end if;
         R.Part := Part_B;
         Get_32 (Buf, Cur, Real_Bits, 8, V, Error);
         if Error /= None then return; end if;
         R.Ship_Type := V;
         --  Vendor id is read raw: model/serial are carved out of its
         --  right-hand bits (ITU-R M.1371 Table 60 note), so the
         --  derivation runs on the raw 6-bit values.
         for I in 0 .. 6 loop
            Get_32 (Buf, Cur, Real_Bits, 6, Raw, Error);
            if Error /= None then return; end if;
            N := Natural (Raw mod 64);
            Vals (I) := N;
            R.Vendor (I + 1) := Text.To_Char (N);
         end loop;
         Last := 7;
         for I in 1 .. 7 loop
            if R.Vendor (I) = '@' then
               Last := I - 1;
               exit;
            end if;
         end loop;
         while Last > 0 and then R.Vendor (Last) = ' ' loop
            pragma Loop_Variant (Decreases => Last);
            pragma Loop_Invariant (Last <= 7);
            Last := Last - 1;
         end loop;
         R.Vendor_Len := Last;
         R.Model := Unsigned_32 (Vals (3) / 4);
         R.Serial :=
           Unsigned_32
             ((Vals (3) mod 4) * 262_144
              + Vals (4) * 4_096
              + Vals (5) * 64
              + Vals (6));
         Get_Text_Field (Buf, Cur, Real_Bits, 7, R.Callsign, Last, Error);
         if Error /= None then return; end if;
         R.Call_Len := Last;
         if Is_Auxiliary (Msg_Mmsi) then
            R.Has_Mothership := True;
            Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
            if Error /= None then return; end if;
            R.Mothership := V;
         else
            Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
            if Error /= None then return; end if;
            R.To_Bow := V;
            Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
            if Error /= None then return; end if;
            R.To_Stern := V;
            Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
            if Error /= None then return; end if;
            R.To_Port := V;
            Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
            if Error /= None then return; end if;
            R.To_Stbd := V;
         end if;
         Skip_Bits (Buf, Cur, Real_Bits, 6, Error);
         if Error /= None then return; end if;
      else
         Error := Bad_Length;
         return;
      end if;
   end Parse_St24;

   procedure Parse_S25
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Single_Slot_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 40 .. 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Addressed := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Structured := B;
      if R.Addressed then
         Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
         if Error /= None then return; end if;
         R.Dest := V;
         Skip_Bits (Buf, Cur, Real_Bits, 2, Error);
         if Error /= None then return; end if;
      end if;
      if R.Structured then
         Get_32 (Buf, Cur, Real_Bits, 16, V, Error);
         if Error /= None then return; end if;
         R.App_Id := V;
      end if;
      R.Data_Bits := Real_Bits - Cur.Pos;
      Get_Data_Field (Buf, Cur, Real_Bits, R.Data_Bits, R.Data, Error);
      if Error /= None then return; end if;
   end Parse_S25;

   procedure Parse_S26
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Multi_Slot_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 60 .. 1_064
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = Real_Bits)
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
      Min_Len : Natural := 60;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Addressed := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Structured := B;
      Min_Len := 60;
      if R.Addressed then
         Min_Len := Min_Len + 32;
      end if;
      if R.Structured then
         Min_Len := Min_Len + 16;
      end if;
      if Real_Bits < Min_Len then
         Error := Bad_Length;
         return;
      end if;
      if R.Addressed then
         Get_32 (Buf, Cur, Real_Bits, 30, V, Error);
         if Error /= None then return; end if;
         R.Dest := V;
      end if;
      if R.Structured then
         Get_32 (Buf, Cur, Real_Bits, 16, V, Error);
         if Error /= None then return; end if;
         R.App_Id := V;
      end if;
      R.Data_Bits := Real_Bits - Cur.Pos - 20;
      Get_Data_Field (Buf, Cur, Real_Bits, R.Data_Bits, R.Data, Error);
      if Error /= None then return; end if;
      Get_32 (Buf, Cur, Real_Bits, 20, V, Error);
      if Error /= None then return; end if;
      R.Radio := V;
   end Parse_S26;

   procedure Parse_Lr27
     (Buf       : Byte_Array;
      Cur       : in out Cursor.Cursor;
      Real_Bits : Bit_Count;
      R         : out Long_Range_Fields;
      Error     : out Error_Kind)
   with
     Pre  => Cursor.Buffer_Matches (Buf, Cur)
       and then Cur.Pos = 38
       and then Real_Bits in 96 .. 168
       and then Real_Bits <= Cur.Total_Bits,
     Post =>
       (if Error = None then Cur.Pos = 96)
     --  Overlong 168-bit type 27 frames observed in the wild are
     --  tolerated: the first 96 bits decode, the tail is ignored.
   is
      V : Unsigned_32 := 0;
      B : Boolean := False;
   begin
      R := (others => <>);
      Error := Truncated;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Accuracy := B;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Raim := B;
      Get_32 (Buf, Cur, Real_Bits, 4, V, Error);
      if Error /= None then return; end if;
      R.Status := V;
      Get_32 (Buf, Cur, Real_Bits, 18, V, Error);
      if Error /= None then return; end if;
      R.Lon := To_Signed (V, 18);
      Get_32 (Buf, Cur, Real_Bits, 17, V, Error);
      if Error /= None then return; end if;
      R.Lat := To_Signed (V, 17);
      Get_32 (Buf, Cur, Real_Bits, 6, V, Error);
      if Error /= None then return; end if;
      R.Speed := V;
      Get_32 (Buf, Cur, Real_Bits, 9, V, Error);
      if Error /= None then return; end if;
      R.Course := V;
      Get_Bool (Buf, Cur, Real_Bits, B, Error);
      if Error /= None then return; end if;
      R.Gnss := B;
      Skip_Bits (Buf, Cur, Real_Bits, 1, Error);
      if Error /= None then return; end if;
   end Parse_Lr27;

   function Parse_Message
     (Payload : String;
      Fill    : Natural) return Decoded_Message
   is
      Buf : Message_Buffer := [others => 0];
      Real_Nat : Natural := 0;
      Real : Bit_Count := 0;
      Cur : Cursor.Cursor := Cursor.First (419);
      Raw : Unsigned_32 := 0;
      Id : Msg_Id_Type := 1;
      Error : Error_Kind := Bad_Length;
   begin
      Error := Bad_Length;
      Unpack (Payload, Fill, Buf, Real_Nat, Error);
      if Error /= None then
         return (Kind => 1, Status => Error, others => <>);
      end if;
      Real := Bit_Count (Real_Nat);
      if Real < 38 then
         Error := Truncated;
         return (Kind => 1, Status => Error, others => <>);
      end if;
      Get_32 (Buf, Cur, Real, 6, Raw, Error);
      if Error /= None then
         return (Kind => 1, Status => Error, others => <>);
      end if;
      if Raw not in 1 .. 27 then
         Error := Unsupported;
         return (Kind => 1, Status => Error, others => <>);
      end if;
      Id := Msg_Id_Type (Raw);
      Get_32 (Buf, Cur, Real, 2, Raw, Error);
      if Error /= None then
         return (Kind => 1, Status => Error, others => <>);
      end if;
      declare
         Repeat : constant Unsigned_32 := Raw;
      begin
         Get_32 (Buf, Cur, Real, 30, Raw, Error);
         if Error /= None then
            return (Kind => 1, Status => Error, others => <>);
         end if;
         case Id is
            when 1 | 2 | 3 =>
               if Real not in 163 .. 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Position_Fields;
               begin
                  Parse_Pos (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  case Id is
                     when 1 =>
                        return (Kind => 1, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Pos => R);
                     when 2 =>
                        return (Kind => 2, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Pos => R);
                     when 3 =>
                        return (Kind => 3, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Pos => R);
                     when others =>
                        return (Kind => 1, Status => Bad_Length, others => <>);
                  end case;
               end;
            when 4 | 11 =>
               if Real /= 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Report_Fields;
               begin
                  Parse_Rep (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  case Id is
                     when 4 =>
                        return (Kind => 4, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Rep => R);
                     when 11 =>
                        return (Kind => 11, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Rep => R);
                     when others =>
                        return (Kind => 1, Status => Bad_Length, others => <>);
                  end case;
               end;
            when 5 =>
               if Real /= 422 and then Real /= 423 and then Real /= 424 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Voyage_Fields;
               begin
                  Parse_Voy (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 5, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Voy => R);
               end;
            when 6 =>
               if Real not in 88 .. 1_008 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Addr_Bin_Fields;
               begin
                  Parse_B6 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 6, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, B6 => R);
               end;
            when 7 | 13 =>
               if Real /= 72 and then Real /= 104 and then Real /= 136
                 and then Real /= 168
               then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Ack_Fields;
               begin
                  Parse_Ack (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  case Id is
                     when 7 =>
                        return (Kind => 7, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Ack => R);
                     when 13 =>
                        return (Kind => 13, Status => Error, Repeat => Repeat,
                                MMSI => Raw, Bit_Length => Real, Ack => R);
                     when others =>
                        return (Kind => 1, Status => Bad_Length, others => <>);
                  end case;
               end;
            when 8 =>
               if Real not in 56 .. 1_008 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Bcast_Fields;
               begin
                  Parse_B8 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 8, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, B8 => R);
               end;
            when 9 =>
               if Real /= 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Sar_Fields;
               begin
                  Parse_Sar (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 9, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Sar => R);
               end;
            when 10 =>
               if Real /= 72 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Inquiry_Fields;
               begin
                  Parse_Inq (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 10, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Iq => R);
               end;
            when 12 =>
               if Real not in 72 .. 1_008 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Safety_Addr_Fields;
               begin
                  Parse_S12 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 12, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, S12 => R);
               end;
            when 14 =>
               if Real not in 40 .. 1_008 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Safety_Bcast_Fields;
               begin
                  Parse_S14 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 14, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, S14 => R);
               end;
            when 15 =>
               if Real /= 88 and then Real /= 110 and then Real /= 112
                 and then Real /= 158 and then Real /= 160
               then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Interrogation_Fields;
               begin
                  Parse_Iq15 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 15, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Iq15 => R);
               end;
            when 16 =>
               if Real /= 96 and then Real /= 144 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Assign_Fields;
               begin
                  Parse_Am16 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 16, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Am16 => R);
               end;
            when 17 =>
               if Real not in 80 .. 816 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Gnss_Fields;
               begin
                  Parse_Dg17 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 17, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Dg17 => R);
               end;
            when 18 =>
               if Real /= 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Class_B_Fields;
               begin
                  Parse_B18 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 18, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, B18 => R);
               end;
            when 19 =>
               if Real /= 312 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Class_B_Ext_Fields;
               begin
                  Parse_B19 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 19, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, B19 => R);
               end;
            when 20 =>
               if Real /= 72 and then Real /= 102 and then Real /= 132
                 and then Real /= 160
               then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Link_Mgmt_Fields;
               begin
                  Parse_Lm20 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 20, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Lm20 => R);
               end;
            when 21 =>
               if Real not in 272 .. 368 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Aton_Fields;
               begin
                  Parse_At21 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 21, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, At21 => R);
               end;
            when 22 =>
               if Real /= 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Channel_Fields;
               begin
                  Parse_Ch22 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 22, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Ch22 => R);
               end;
            when 23 =>
               if Real /= 160 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Group_Fields;
               begin
                  Parse_Gr23 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 23, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Gr23 => R);
               end;
            when 24 =>
               if Real not in 160 .. 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Static_Fields;
               begin
                  Parse_St24 (Buf, Cur, Real, Raw, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 24, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, St24 => R);
               end;
            when 25 =>
               if Real not in 40 .. 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Single_Slot_Fields;
               begin
                  Parse_S25 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 25, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, S25 => R);
               end;
            when 26 =>
               if Real not in 60 .. 1_064 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Multi_Slot_Fields;
               begin
                  Parse_S26 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 26, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, S26 => R);
               end;
            when 27 =>
               if Real not in 96 .. 168 then
                  Error := Bad_Length;
                  return (Kind => 1, Status => Error, others => <>);
               end if;
               declare
                  R : Long_Range_Fields;
               begin
                  Parse_Lr27 (Buf, Cur, Real, R, Error);
                  if Error /= None then
                     return (Kind => 1, Status => Error, others => <>);
                  end if;
                  return (Kind => 27, Status => Error, Repeat => Repeat,
                          MMSI => Raw, Bit_Length => Real, Lr27 => R);
               end;
         end case;
      end;
   end Parse_Message;

end Ais_Spot.Decode;
