--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  AIS message decoder (ITU-R M.1371 messages 1 .. 27).
--
--  Field maps follow ITU-R M.1371 table order and were cross-checked
--  against the bit offsets in gpsd driver_ais.c (BSD-2-Clause); the
--  implementation below is independent. This is an unofficial
--  implementation with no affiliation to ITU, IEC, or NMEA authors.
--
--  Entry point is Parse_Message: 6-bit payload plus fill bits in,
--  Decoded_Message out. Every length rule is enforced fail-closed:
--  short, overlong (outside the documented tolerance), or inconsistent
--  input returns Error /= None and a zeroed message. No exceptions,
--  SPARK Silver.
--
--  Units: positions are 1/10_000 minute (E+/N+) unless noted; speeds
--  are 1/10 knot; courses are 1/10 degree. Unavailable markers are
--  exposed raw (SOG 1023, longitude 181 deg = 108_600_000, latitude
--  91 deg = 54_600_000, COG 3600, heading 511, timestamp 60).

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with Spark_Bits; use Spark_Bits;

package Ais_Spot.Decode is

   Max_Payload_Chars : constant := 558;
   Max_Message_Bytes : constant := 419;
   Max_Bin_Data_Bytes : constant := 128;

   subtype Message_Buffer is Byte_Array (1 .. Max_Message_Bytes);
   subtype Bin_Data_Buffer is Byte_Array (1 .. Max_Bin_Data_Bytes);

   --  Two's-complement extraction for signed fields up to 30 bits.
   function To_Signed (Value : Unsigned_32; Bits : Natural) return Integer_32
   with Pre => Bits in 1 .. 30;

   --  Degree helpers (callers check unavailable markers first).
   function Lon_To_Degrees (Minutes_10000 : Integer_32) return Float;
   function Lat_To_Degrees (Minutes_10000 : Integer_32) return Float;

   --  Auxiliary craft (98MIDXXXX) carry a mothership MMSI in type 24B
   --  instead of dimensions.
   function Is_Auxiliary (MMSI : Unsigned_32) return Boolean;

   --  ---- Per-message fields (header Repeat/MMSI live on Decoded_Message).

   type Position_Fields is record
      Nav_Status  : Unsigned_32 := 0;
      Turn        : Integer_32 := 0;
      Speed       : Unsigned_32 := 0;
      Accuracy    : Boolean := False;
      Lon         : Integer_32 := 0;
      Lat         : Integer_32 := 0;
      Course      : Unsigned_32 := 0;
      Heading     : Unsigned_32 := 0;
      Second      : Unsigned_32 := 0;
      Maneuver    : Unsigned_32 := 0;
      Raim        : Boolean := False;
      Radio       : Unsigned_32 := 0;
      Radio_Valid : Boolean := False;
   end record;

   type Report_Fields is record
      Year     : Unsigned_32 := 0;
      Month    : Unsigned_32 := 0;
      Day      : Unsigned_32 := 0;
      Hour     : Unsigned_32 := 0;
      Minute   : Unsigned_32 := 0;
      Second   : Unsigned_32 := 0;
      Accuracy : Boolean := False;
      Lon      : Integer_32 := 0;
      Lat      : Integer_32 := 0;
      EPFD     : Unsigned_32 := 0;
      Raim     : Boolean := False;
      Radio    : Unsigned_32 := 0;
   end record;

   subtype Callsign_String is String (1 .. 7);
   subtype Name_String is String (1 .. 20);
   subtype Dest_String is String (1 .. 20);

   type Voyage_Fields is record
      Ais_Version : Unsigned_32 := 0;
      Imo         : Unsigned_32 := 0;
      Callsign    : Callsign_String := [others => ' '];
      Call_Len    : Natural range 0 .. 7 := 0;
      Name        : Name_String := [others => ' '];
      Name_Len    : Natural range 0 .. 20 := 0;
      Ship_Type   : Unsigned_32 := 0;
      To_Bow      : Unsigned_32 := 0;
      To_Stern    : Unsigned_32 := 0;
      To_Port     : Unsigned_32 := 0;
      To_Stbd     : Unsigned_32 := 0;
      EPFD        : Unsigned_32 := 0;
      Month       : Unsigned_32 := 0;
      Day         : Unsigned_32 := 0;
      Hour        : Unsigned_32 := 0;
      Minute      : Unsigned_32 := 0;
      Draught     : Unsigned_32 := 0;
      Dest        : Dest_String := [others => ' '];
      Dest_Len    : Natural range 0 .. 20 := 0;
      DTE         : Boolean := False;
      DTE_Valid   : Boolean := False;
   end record;

   type Mmsi_Array_4 is array (Positive range 1 .. 4) of Unsigned_32;
   type Seq_Array_4 is array (Positive range 1 .. 4) of Unsigned_32;

   type Ack_Fields is record
      Count : Positive range 1 .. 4 := 1;
      MMSI  : Mmsi_Array_4 := [others => 0];
      Seqno : Seq_Array_4 := [others => 0];
   end record;

   type Addr_Bin_Fields is record
      Seqno     : Unsigned_32 := 0;
      Dest      : Unsigned_32 := 0;
      Retransmit : Boolean := False;
      Dac       : Unsigned_32 := 0;
      Fid       : Unsigned_32 := 0;
      Data_Bits : Natural range 0 .. 1008 := 0;
      Data      : Bin_Data_Buffer := [others => 0];
   end record;

   type Bcast_Fields is record
      Dac       : Unsigned_32 := 0;
      Fid       : Unsigned_32 := 0;
      Data_Bits : Natural range 0 .. 1008 := 0;
      Data      : Bin_Data_Buffer := [others => 0];
   end record;

   type Sar_Fields is record
      Alt      : Unsigned_32 := 0;
      Speed    : Unsigned_32 := 0;
      Accuracy : Boolean := False;
      Lon      : Integer_32 := 0;
      Lat      : Integer_32 := 0;
      Course   : Unsigned_32 := 0;
      Second   : Unsigned_32 := 0;
      Regional : Unsigned_32 := 0;
      DTE      : Boolean := False;
      Assigned : Boolean := False;
      Raim     : Boolean := False;
      Radio    : Unsigned_32 := 0;
   end record;

   type Inquiry_Fields is record
      Dest : Unsigned_32 := 0;
   end record;

   subtype Safety_Text_156 is String (1 .. 156);
   subtype Safety_Text_161 is String (1 .. 161);

   type Safety_Addr_Fields is record
      Seqno     : Unsigned_32 := 0;
      Dest      : Unsigned_32 := 0;
      Retransmit : Boolean := False;
      Text      : Safety_Text_156 := [others => ' '];
      Text_Len  : Natural range 0 .. 156 := 0;
   end record;

   type Safety_Bcast_Fields is record
      Text     : Safety_Text_161 := [others => ' '];
      Text_Len : Natural range 0 .. 161 := 0;
   end record;

   type Interrogation_Fields is record
      Mmsi_1    : Unsigned_32 := 0;
      Type_1_1  : Unsigned_32 := 0;
      Offset_1_1 : Unsigned_32 := 0;
      Has_1_2   : Boolean := False;
      Type_1_2  : Unsigned_32 := 0;
      Offset_1_2 : Unsigned_32 := 0;
      Has_2     : Boolean := False;
      Mmsi_2    : Unsigned_32 := 0;
      Type_2_1  : Unsigned_32 := 0;
      Offset_2_1 : Unsigned_32 := 0;
   end record;

   type Assign_Fields is record
      Mmsi_1    : Unsigned_32 := 0;
      Offset_1  : Unsigned_32 := 0;
      Incr_1    : Unsigned_32 := 0;
      Has_Second : Boolean := False;
      Mmsi_2    : Unsigned_32 := 0;
      Offset_2  : Unsigned_32 := 0;
      Incr_2    : Unsigned_32 := 0;
   end record;

   type Gnss_Fields is record
      Lon       : Integer_32 := 0;
      Lat       : Integer_32 := 0;
      Data_Bits : Natural range 0 .. 736 := 0;
      Data      : Bin_Data_Buffer := [others => 0];
   end record;

   type Class_B_Fields is record
      Reserved  : Unsigned_32 := 0;
      Speed     : Unsigned_32 := 0;
      Accuracy  : Boolean := False;
      Lon       : Integer_32 := 0;
      Lat       : Integer_32 := 0;
      Course    : Unsigned_32 := 0;
      Heading   : Unsigned_32 := 0;
      Second    : Unsigned_32 := 0;
      Regional  : Unsigned_32 := 0;
      CS        : Boolean := False;
      Display   : Boolean := False;
      DSC       : Boolean := False;
      Band      : Boolean := False;
      Msg22     : Boolean := False;
      Assigned  : Boolean := False;
      Raim      : Boolean := False;
      Radio     : Unsigned_32 := 0;
   end record;

   type Class_B_Ext_Fields is record
      Reserved  : Unsigned_32 := 0;
      Speed     : Unsigned_32 := 0;
      Accuracy  : Boolean := False;
      Lon       : Integer_32 := 0;
      Lat       : Integer_32 := 0;
      Course    : Unsigned_32 := 0;
      Heading   : Unsigned_32 := 0;
      Second    : Unsigned_32 := 0;
      Regional  : Unsigned_32 := 0;
      Name      : Name_String := [others => ' '];
      Name_Len  : Natural range 0 .. 20 := 0;
      Ship_Type : Unsigned_32 := 0;
      To_Bow    : Unsigned_32 := 0;
      To_Stern  : Unsigned_32 := 0;
      To_Port   : Unsigned_32 := 0;
      To_Stbd   : Unsigned_32 := 0;
      EPFD      : Unsigned_32 := 0;
      Raim      : Boolean := False;
      DTE       : Boolean := False;
      Assigned  : Boolean := False;
   end record;

   type Station_Entry is record
      Offset    : Unsigned_32 := 0;
      Number    : Unsigned_32 := 0;
      Timeout   : Unsigned_32 := 0;
      Increment : Unsigned_32 := 0;
   end record;

   type Station_Array_4 is array (Positive range 1 .. 4) of Station_Entry;

   type Link_Mgmt_Fields is record
      Count    : Positive range 1 .. 4 := 1;
      Stations : Station_Array_4 :=
        [others => (Offset => 0, Number => 0, Timeout => 0, Increment => 0)];
   end record;

   subtype Aton_Name_String is String (1 .. 36);

   type Aton_Fields is record
      Aid_Type     : Unsigned_32 := 0;
      Name         : Aton_Name_String := [others => ' '];
      Name_Len     : Natural range 0 .. 36 := 0;
      Accuracy     : Boolean := False;
      Lon          : Integer_32 := 0;
      Lat          : Integer_32 := 0;
      To_Bow       : Unsigned_32 := 0;
      To_Stern     : Unsigned_32 := 0;
      To_Port      : Unsigned_32 := 0;
      To_Stbd      : Unsigned_32 := 0;
      EPFD         : Unsigned_32 := 0;
      Second       : Unsigned_32 := 0;
      Off_Position : Boolean := False;
      Regional     : Unsigned_32 := 0;
      Raim         : Boolean := False;
      Virtual      : Boolean := False;
      Assigned     : Boolean := False;
   end record;

   type Channel_Fields is record
      Chan_A    : Unsigned_32 := 0;
      Chan_B    : Unsigned_32 := 0;
      TxRx      : Unsigned_32 := 0;
      Power     : Boolean := False;
      Addressed : Boolean := False;
      Ne_Lon    : Integer_32 := 0;
      Ne_Lat    : Integer_32 := 0;
      Sw_Lon    : Integer_32 := 0;
      Sw_Lat    : Integer_32 := 0;
      Dest_1    : Unsigned_32 := 0;
      Dest_2    : Unsigned_32 := 0;
      Band_A    : Boolean := False;
      Band_B    : Boolean := False;
      Zone_Size : Unsigned_32 := 0;
   end record;

   type Group_Fields is record
      Ne_Lon       : Integer_32 := 0;
      Ne_Lat       : Integer_32 := 0;
      Sw_Lon       : Integer_32 := 0;
      Sw_Lat       : Integer_32 := 0;
      Station_Type : Unsigned_32 := 0;
      Ship_Type    : Unsigned_32 := 0;
      TxRx         : Unsigned_32 := 0;
      Interval     : Unsigned_32 := 0;
      Quiet        : Unsigned_32 := 0;
   end record;

   type Part_Kind is (Part_A, Part_B);

   subtype Vendor_String is String (1 .. 7);

   type Static_Fields is record
      Part          : Part_Kind := Part_A;
      Name          : Name_String := [others => ' '];
      Name_Len      : Natural range 0 .. 20 := 0;
      Ship_Type     : Unsigned_32 := 0;
      Vendor        : Vendor_String := [others => ' '];
      Vendor_Len    : Natural range 0 .. 7 := 0;
      Model         : Unsigned_32 := 0;
      Serial        : Unsigned_32 := 0;
      Callsign      : Callsign_String := [others => ' '];
      Call_Len      : Natural range 0 .. 7 := 0;
      Has_Mothership : Boolean := False;
      Mothership    : Unsigned_32 := 0;
      To_Bow        : Unsigned_32 := 0;
      To_Stern      : Unsigned_32 := 0;
      To_Port       : Unsigned_32 := 0;
      To_Stbd       : Unsigned_32 := 0;
   end record;

   type Single_Slot_Fields is record
      Addressed : Boolean := False;
      Structured : Boolean := False;
      Dest      : Unsigned_32 := 0;
      App_Id    : Unsigned_32 := 0;
      Data_Bits : Natural range 0 .. 128 := 0;
      Data      : Bin_Data_Buffer := [others => 0];
   end record;

   type Multi_Slot_Fields is record
      Addressed : Boolean := False;
      Structured : Boolean := False;
      Dest      : Unsigned_32 := 0;
      App_Id    : Unsigned_32 := 0;
      Data_Bits : Natural range 0 .. 1004 := 0;
      Data      : Bin_Data_Buffer := [others => 0];
      Radio     : Unsigned_32 := 0;
   end record;

   type Long_Range_Fields is record
      Accuracy : Boolean := False;
      Raim     : Boolean := False;
      Status   : Unsigned_32 := 0;
      Lon      : Integer_32 := 0;
      Lat      : Integer_32 := 0;
      Speed    : Unsigned_32 := 0;
      Course   : Unsigned_32 := 0;
      Gnss     : Boolean := False;
   end record;

   type Decoded_Message (Kind : Msg_Id_Type := 1) is record
      Status     : Error_Kind := None;
      Repeat     : Unsigned_32 := 0;
      MMSI       : Unsigned_32 := 0;
      Bit_Length : Natural := 0;
      case Kind is
         when 1 | 2 | 3 => Pos  : Position_Fields;
         when 4 | 11    => Rep  : Report_Fields;
         when 5         => Voy  : Voyage_Fields;
         when 6         => B6   : Addr_Bin_Fields;
         when 7 | 13    => Ack  : Ack_Fields;
         when 8         => B8   : Bcast_Fields;
         when 9         => Sar  : Sar_Fields;
         when 10        => Iq   : Inquiry_Fields;
         when 12        => S12  : Safety_Addr_Fields;
         when 14        => S14  : Safety_Bcast_Fields;
         when 15        => Iq15 : Interrogation_Fields;
         when 16        => Am16 : Assign_Fields;
         when 17        => Dg17 : Gnss_Fields;
         when 18        => B18  : Class_B_Fields;
         when 19        => B19  : Class_B_Ext_Fields;
         when 20        => Lm20 : Link_Mgmt_Fields;
         when 21        => At21 : Aton_Fields;
         when 22        => Ch22 : Channel_Fields;
         when 23        => Gr23 : Group_Fields;
         when 24        => St24 : Static_Fields;
         when 25        => S25  : Single_Slot_Fields;
         when 26        => S26  : Multi_Slot_Fields;
         when 27        => Lr27 : Long_Range_Fields;
      end case;
   end record;

   --  Decode one reassembled payload (6-bit armor + fill bits).
   --  Returned by value so the discriminant is chosen at construction;
   --  check Status (field of the result) before reading Kind-specific
   --  components. On Status /= None the message is Kind 1 and zeroed.
   function Parse_Message
     (Payload : String;
      Fill    : Natural) return Decoded_Message
   with
     Pre  => Payload'Length in 1 .. Max_Payload_Chars
       and then Fill <= 5,
     Post =>
       (if Parse_Message'Result.Status = None then
          Parse_Message'Result.Bit_Length = Payload'Length * 6 - Fill);

end Ais_Spot.Decode;
