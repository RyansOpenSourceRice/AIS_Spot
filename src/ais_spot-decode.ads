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

    --  DAC/FID structured binary subtypes (v0.2 fixed forms plus the
    --  v0.3 IMO289 variable forms). Unknown (DAC, FID, length) triples
    --  leave Structured False and the Detail discriminant at Sub*_None;
    --  the raw envelope fields (Dac, Fid, Data_Bits, Data) always carry
    --  the payload bytes.

    subtype Port_Code_5 is String (1 .. 5);
    subtype Cargo_Text_20 is String (1 .. 20);
    subtype Imd_Text_4 is String (1 .. 4);
    subtype Port_Text_20 is String (1 .. 20);
    subtype Dest_Code_5 is String (1 .. 5);
    subtype Berth_Text_20 is String (1 .. 20);
    subtype Vin_Text_8 is String (1 .. 8);
    subtype Country_Code_2 is String (1 .. 2);
    subtype Locode_Text_3 is String (1 .. 3);
    subtype Section_Text_5 is String (1 .. 5);
    subtype Terminal_Text_5 is String (1 .. 5);
    subtype Hecto_Text_5 is String (1 .. 5);
    subtype Station_Text_20 is String (1 .. 20);

    type Emma_Value is range -255 .. 255;

    type Dci_Fields is record
       Last_Port     : Port_Code_5 := [others => ' '];
       Last_Port_Len : Natural range 0 .. 5 := 0;
       L_Month       : Unsigned_32 := 0;
       L_Day         : Unsigned_32 := 0;
       L_Hour        : Unsigned_32 := 0;
       L_Minute      : Unsigned_32 := 0;
       Next_Port     : Port_Code_5 := [others => ' '];
       Next_Port_Len : Natural range 0 .. 5 := 0;
       N_Month       : Unsigned_32 := 0;
       N_Day         : Unsigned_32 := 0;
       N_Hour        : Unsigned_32 := 0;
       N_Minute      : Unsigned_32 := 0;
       Dangerous     : Cargo_Text_20 := [others => ' '];
       Dangerous_Len : Natural range 0 .. 20 := 0;
       Imd           : Imd_Text_4 := [others => ' '];
       Imd_Len       : Natural range 0 .. 4 := 0;
       Un_Id         : Unsigned_32 := 0;
       Amount        : Unsigned_32 := 0;
       Unit          : Unsigned_32 := 0;
    end record;

    type Persons_Fields is record
       Persons : Unsigned_32 := 0;
    end record;

    type Clearance_Fields is record
       Linkage    : Unsigned_32 := 0;
       Month      : Unsigned_32 := 0;
       Day        : Unsigned_32 := 0;
       Hour       : Unsigned_32 := 0;
       Minute     : Unsigned_32 := 0;
       Portname   : Port_Text_20 := [others => ' '];
       Port_Len   : Natural range 0 .. 20 := 0;
       Dest       : Dest_Code_5 := [others => ' '];
       Dest_Len   : Natural range 0 .. 5 := 0;
       Lon        : Integer_32 := 0;
       Lat        : Integer_32 := 0;
    end record;

    type Berth_Service is
      (Agent, Fuel, Chandler, Stevedore, Electrical, Water, Customs,
       Cartage, Crane, Lift, Medical, Nav_Repair, Provisions, Ship_Repair,
       Surveyor, Steam, Tugs, Solid_Waste, Liquid_Waste, Hazardous_Waste,
       Ballast, Additional, Regional_1, Regional_2, Future_1, Future_2);

    type Service_Array is array (Berth_Service) of Unsigned_32;

    type Berthing_Fields is record
       Linkage     : Unsigned_32 := 0;
       Berth_Length : Unsigned_32 := 0;
       Berth_Depth : Unsigned_32 := 0;
       Position    : Unsigned_32 := 0;
       Month       : Unsigned_32 := 0;
       Day         : Unsigned_32 := 0;
       Hour        : Unsigned_32 := 0;
       Minute      : Unsigned_32 := 0;
       Available   : Boolean := False;
       Services    : Service_Array := [others => 0];
       Berth_Name  : Berth_Text_20 := [others => ' '];
       Berth_Len   : Natural range 0 .. 20 := 0;
       Berth_Lon   : Integer_32 := 0;
       Berth_Lat   : Integer_32 := 0;
    end record;

    type Eta_Fields is record
       Country     : Country_Code_2 := [others => ' '];
       Country_Len : Natural range 0 .. 2 := 0;
       Locode      : Locode_Text_3 := [others => ' '];
       Locode_Len  : Natural range 0 .. 3 := 0;
       Section     : Section_Text_5 := [others => ' '];
       Section_Len : Natural range 0 .. 5 := 0;
       Terminal    : Terminal_Text_5 := [others => ' '];
       Terminal_Len : Natural range 0 .. 5 := 0;
       Hectometre  : Hecto_Text_5 := [others => ' '];
       Hecto_Len   : Natural range 0 .. 5 := 0;
       Month       : Unsigned_32 := 0;
       Day         : Unsigned_32 := 0;
       Hour        : Unsigned_32 := 0;
       Minute      : Unsigned_32 := 0;
       Tugs        : Unsigned_32 := 0;
       Airdraught  : Unsigned_32 := 0;
    end record;

    type Rta_Fields is record
       Country     : Country_Code_2 := [others => ' '];
       Country_Len : Natural range 0 .. 2 := 0;
       Locode      : Locode_Text_3 := [others => ' '];
       Locode_Len  : Natural range 0 .. 3 := 0;
       Section     : Section_Text_5 := [others => ' '];
       Section_Len : Natural range 0 .. 5 := 0;
       Terminal    : Terminal_Text_5 := [others => ' '];
       Terminal_Len : Natural range 0 .. 5 := 0;
       Hectometre  : Hecto_Text_5 := [others => ' '];
       Hecto_Len   : Natural range 0 .. 5 := 0;
       Month       : Unsigned_32 := 0;
       Day         : Unsigned_32 := 0;
       Hour        : Unsigned_32 := 0;
       Minute      : Unsigned_32 := 0;
       Status      : Unsigned_32 := 0;
    end record;

    type Persons200_Fields is record
       Crew       : Unsigned_32 := 0;
       Passengers : Unsigned_32 := 0;
       Personnel  : Unsigned_32 := 0;
    end record;

    type AtonMon_Fields is record
       Ana_Int  : Unsigned_32 := 0;
       Ana_Ext1 : Unsigned_32 := 0;
       Ana_Ext2 : Unsigned_32 := 0;
       Racon    : Unsigned_32 := 0;
       Light    : Unsigned_32 := 0;
       Alarm    : Boolean := False;
       Stat_Ext : Unsigned_32 := 0;
       Off_Pos  : Boolean := False;
    end record;

    type Met_Fields is record
       Lat         : Integer_32 := 0;
       Lon         : Integer_32 := 0;
       Day         : Unsigned_32 := 0;
       Hour        : Unsigned_32 := 0;
       Minute      : Unsigned_32 := 0;
       Wind_Speed  : Unsigned_32 := 0;
       Wind_Gust   : Unsigned_32 := 0;
       Wind_Dir    : Unsigned_32 := 0;
       Gust_Dir    : Unsigned_32 := 0;
       Air_Temp    : Unsigned_32 := 0;
       Humidity    : Unsigned_32 := 0;
       Dew_Point   : Unsigned_32 := 0;
       Pressure    : Unsigned_32 := 0;
       Press_Trend : Unsigned_32 := 0;
       Visibility  : Unsigned_32 := 0;
       Water_Level : Unsigned_32 := 0;
       Level_Trend : Unsigned_32 := 0;
       C_Speed     : Unsigned_32 := 0;
       C_Dir       : Unsigned_32 := 0;
       C_Speed_2   : Unsigned_32 := 0;
       C_Dir_2     : Unsigned_32 := 0;
       C_Depth_2   : Unsigned_32 := 0;
       C_Speed_3   : Unsigned_32 := 0;
       C_Dir_3     : Unsigned_32 := 0;
       C_Depth_3   : Unsigned_32 := 0;
       Wave_Height : Unsigned_32 := 0;
       Wave_Period : Unsigned_32 := 0;
       Wave_Dir    : Unsigned_32 := 0;
       Swell_Height : Unsigned_32 := 0;
       Swell_Period : Unsigned_32 := 0;
       Swell_Dir   : Unsigned_32 := 0;
       Sea_State   : Unsigned_32 := 0;
       Water_Temp  : Unsigned_32 := 0;
       Precip_Type : Unsigned_32 := 0;
       Salinity    : Unsigned_32 := 0;
       Ice         : Unsigned_32 := 0;
    end record;

    type Signal_Fields is record
       Linkage    : Unsigned_32 := 0;
       Station    : Station_Text_20 := [others => ' '];
       Station_Len : Natural range 0 .. 20 := 0;
       Lon        : Integer_32 := 0;
       Lat        : Integer_32 := 0;
       Status     : Unsigned_32 := 0;
       Signal     : Unsigned_32 := 0;
       Hour       : Unsigned_32 := 0;
       Minute     : Unsigned_32 := 0;
       Nextsignal : Unsigned_32 := 0;
    end record;

    type Met31_Fields is record
       Lon         : Integer_32 := 0;
       Lat         : Integer_32 := 0;
       Accuracy    : Boolean := False;
       Day         : Unsigned_32 := 0;
       Hour        : Unsigned_32 := 0;
       Minute      : Unsigned_32 := 0;
       Wind_Speed  : Unsigned_32 := 0;
       Wind_Gust   : Unsigned_32 := 0;
       Wind_Dir    : Unsigned_32 := 0;
       Gust_Dir    : Unsigned_32 := 0;
       Air_Temp    : Integer_32 := 0;
       Humidity    : Unsigned_32 := 0;
       Dew_Point   : Integer_32 := 0;
       Pressure    : Unsigned_32 := 0;
       Press_Trend : Unsigned_32 := 0;
       Vis_Greater : Boolean := False;
       Visibility  : Unsigned_32 := 0;
       Water_Level : Unsigned_32 := 0;
       Level_Trend : Unsigned_32 := 0;
       C_Speed     : Unsigned_32 := 0;
       C_Dir       : Unsigned_32 := 0;
       C_Speed_2   : Unsigned_32 := 0;
       C_Dir_2     : Unsigned_32 := 0;
       C_Depth_2   : Unsigned_32 := 0;
       C_Speed_3   : Unsigned_32 := 0;
       C_Dir_3     : Unsigned_32 := 0;
       C_Depth_3   : Unsigned_32 := 0;
       Wave_Height : Unsigned_32 := 0;
       Wave_Period : Unsigned_32 := 0;
       Wave_Dir    : Unsigned_32 := 0;
       Swell_Height : Unsigned_32 := 0;
       Swell_Period : Unsigned_32 := 0;
       Swell_Dir   : Unsigned_32 := 0;
       Sea_State   : Unsigned_32 := 0;
       Water_Temp  : Integer_32 := 0;
       Precip_Type : Unsigned_32 := 0;
       Salinity    : Unsigned_32 := 0;
       Ice         : Unsigned_32 := 0;
    end record;

    type Static200_Fields is record
       Vin        : Vin_Text_8 := [others => ' '];
       Vin_Len    : Natural range 0 .. 8 := 0;
       Length     : Unsigned_32 := 0;
       Beam       : Unsigned_32 := 0;
       Ship_Type  : Unsigned_32 := 0;
       Hazard     : Unsigned_32 := 0;
       Draught    : Unsigned_32 := 0;
       Loaded     : Unsigned_32 := 0;
       Speed_Q    : Boolean := False;
       Course_Q   : Boolean := False;
       Heading_Q  : Boolean := False;
    end record;

    type Emma_Fields is record
       Start_Year   : Unsigned_32 := 0;
       Start_Month  : Unsigned_32 := 0;
       Start_Day    : Unsigned_32 := 0;
       End_Year     : Unsigned_32 := 0;
       End_Month    : Unsigned_32 := 0;
       End_Day      : Unsigned_32 := 0;
       Start_Hour   : Unsigned_32 := 0;
       Start_Minute : Unsigned_32 := 0;
       End_Hour     : Unsigned_32 := 0;
       End_Minute   : Unsigned_32 := 0;
       Start_Lon    : Integer_32 := 0;
       Start_Lat    : Integer_32 := 0;
       End_Lon      : Integer_32 := 0;
       End_Lat      : Integer_32 := 0;
       Etype        : Unsigned_32 := 0;
       Min          : Emma_Value := 0;
       Max          : Emma_Value := 0;
       Intensity    : Unsigned_32 := 0;
       Wind         : Unsigned_32 := 0;
    end record;

    type Gauge_Entry is record
       Id    : Unsigned_32 := 0;
       Level : Integer_32 := 0;
    end record;

    type Gauge_Array is array (Positive range 1 .. 4) of Gauge_Entry;

    type Water_Fields is record
       Country     : Country_Code_2 := [others => ' '];
       Country_Len : Natural range 0 .. 2 := 0;
       Gauges      : Gauge_Array :=
         [others => (Id => 0, Level => 0)];
       Ngauges     : Natural range 0 .. 4 := 0;
    end record;

    type Signal40_Fields is record
       Lon       : Integer_32 := 0;
       Lat       : Integer_32 := 0;
       Form      : Unsigned_32 := 0;
       Facing    : Unsigned_32 := 0;
       Direction : Unsigned_32 := 0;
       Status    : Unsigned_32 := 0;
    end record;

    --  Tidal window (DAC 1 FI 14 IMO236, DAC 1 FI 32 IMO289).
    --  Raw values only: FI 14 carries latitude first at 1/10000 minute,
    --  FI 32 longitude first at 1/1000 minute (Imo289 marks the layout).
    type Tidal_Point is record
       Lon         : Integer_32 := 0;
       Lat         : Integer_32 := 0;
       From_Hour   : Unsigned_32 := 0;
       From_Minute : Unsigned_32 := 0;
       To_Hour     : Unsigned_32 := 0;
       To_Minute   : Unsigned_32 := 0;
       Direction   : Unsigned_32 := 0;
       Speed       : Unsigned_32 := 0;
    end record;

    type Tidal_Array_3 is array (Positive range 1 .. 3) of Tidal_Point;

    type Tidal_Fields is record
       Imo289 : Boolean := False;
       Month  : Unsigned_32 := 0;
       Day    : Unsigned_32 := 0;
       Count  : Natural range 0 .. 3 := 0;
       Points : Tidal_Array_3 :=
         [others => Tidal_Point'(others => <>)];
    end record;

    --  Area notice (DAC 1 FI 23 addressed, DAC 1 FI 22 broadcast).
    --  Header plus 1-10 fixed 87-bit sub-area records. All shape fields
    --  live in one flat record so the array is definite; fields that do
    --  not apply to a shape stay zero.
    Max_Subareas : constant := 10;

    subtype Area_Text_14 is String (1 .. 14);

    type Bearing_Array_4 is array (Positive range 1 .. 4) of Unsigned_32;

    type Subarea_Fields is record
       Shape       : Unsigned_32 := 0;
       Scale       : Unsigned_32 := 0;
       Lon         : Integer_32 := 0;
       Lat         : Integer_32 := 0;
       Precision   : Unsigned_32 := 0;
       Radius      : Unsigned_32 := 0;
       East        : Unsigned_32 := 0;
       North       : Unsigned_32 := 0;
       Orientation : Unsigned_32 := 0;
       Left_Bound  : Unsigned_32 := 0;
       Right_Bound : Unsigned_32 := 0;
       Bearings    : Bearing_Array_4 := [others => 0];
       Distances   : Bearing_Array_4 := [others => 0];
       Text        : Area_Text_14 := [others => ' '];
       Text_Len    : Natural range 0 .. 14 := 0;
    end record;

    type Subarea_Array_10 is array (Positive range 1 .. Max_Subareas)
      of Subarea_Fields;

    type Area_Fields is record
       Linkage  : Unsigned_32 := 0;
       Notice   : Unsigned_32 := 0;
       Month    : Unsigned_32 := 0;
       Day      : Unsigned_32 := 0;
       Hour     : Unsigned_32 := 0;
       Minute   : Unsigned_32 := 0;
       Duration : Unsigned_32 := 0;
       Count    : Natural range 0 .. Max_Subareas := 0;
       Subareas : Subarea_Array_10 :=
         [others => Subarea_Fields'(others => <>)];
    end record;

    --  Dangerous cargo indication, IMO289 layout (DAC 1 FI 25).
    type Cargo_Entry is record
       Code    : Unsigned_32 := 0;
       Subtype_Code : Unsigned_32 := 0;
    end record;

    type Cargo_Array_28 is array (Positive range 1 .. 28) of Cargo_Entry;

    type Dci289_Fields is record
       Unit   : Unsigned_32 := 0;
       Amount : Unsigned_32 := 0;
       Count  : Natural range 0 .. 28 := 0;
       Cargos : Cargo_Array_28 :=
         [others => (Code => 0, Subtype_Code => 0)];
    end record;

    --  Route information, IMO289 addressed layout (DAC 1 FI 28).
    type Waypoint_Entry is record
       Lon : Integer_32 := 0;
       Lat : Integer_32 := 0;
    end record;

    type Waypoint_Array_16 is array (Positive range 1 .. 16)
      of Waypoint_Entry;

    type Route_Fields is record
       Linkage   : Unsigned_32 := 0;
       Sender    : Unsigned_32 := 0;
       Route_Type : Unsigned_32 := 0;
       Month     : Unsigned_32 := 0;
       Day       : Unsigned_32 := 0;
       Hour      : Unsigned_32 := 0;
       Minute    : Unsigned_32 := 0;
       Duration  : Unsigned_32 := 0;
       Waycount  : Unsigned_32 := 0;
       Count     : Natural range 0 .. 16 := 0;
       Waypoints : Waypoint_Array_16 :=
         [others => (Lon => 0, Lat => 0)];
    end record;

    --  Text description, IMO289 addressed layout (DAC 1 FI 30).
    subtype Text_155 is String (1 .. 155);

    type Text6_Fields is record
       Linkage  : Unsigned_32 := 0;
       Text     : Text_155 := [others => ' '];
       Text_Len : Natural range 0 .. 155 := 0;
    end record;

    --  Extended ship static and voyage data, IMO236 (DAC 1 FI 15).
    type Ext_Static_Fields is record
       Airdraught : Unsigned_32 := 0;
    end record;

    --  VTS-generated/synthetic targets, IMO289 (DAC 1 FI 17).
    type Target_Entry is record
       Id_Type : Unsigned_32 := 0;
       Id      : Unsigned_64 := 0;
       Lat     : Integer_32 := 0;
       Lon     : Integer_32 := 0;
       Course  : Unsigned_32 := 0;
       Second  : Unsigned_32 := 0;
       Speed   : Unsigned_32 := 0;
    end record;

    type Target_Array_4 is array (Positive range 1 .. 4)
      of Target_Entry;

    type Vts_Fields is record
       Count   : Natural range 0 .. 4 := 0;
       Targets : Target_Array_4 :=
         [others => Target_Entry'(others => <>)];
    end record;

    --  Weather observation report from ship, IMO289 (DAC 1 FI 21).
    --  Both layouts are fixed at 360 bits and selected by the WMO bit.
    subtype Wx_Location_20 is String (1 .. 20);

    type Wx_Fields is record
       Location    : Wx_Location_20 := [others => ' '];
       Location_Len : Natural range 0 .. 20 := 0;
       Lon         : Integer_32 := 0;
       Lat         : Integer_32 := 0;
       Day         : Unsigned_32 := 0;
       Hour        : Unsigned_32 := 0;
       Minute      : Unsigned_32 := 0;
       Weather     : Unsigned_32 := 0;
       Vis_Limit   : Boolean := False;
       Visibility  : Unsigned_32 := 0;
       Humidity    : Unsigned_32 := 0;
       Wind_Speed  : Unsigned_32 := 0;
       Wind_Dir    : Unsigned_32 := 0;
       Pressure    : Unsigned_32 := 0;
       Press_Trend : Unsigned_32 := 0;
       Air_Temp    : Unsigned_32 := 0;
       Water_Temp  : Unsigned_32 := 0;
       Wave_Period : Unsigned_32 := 0;
       Wave_Height : Unsigned_32 := 0;
       Wave_Dir    : Unsigned_32 := 0;
       Swell_Height : Unsigned_32 := 0;
       Swell_Dir   : Unsigned_32 := 0;
       Swell_Period : Unsigned_32 := 0;
    end record;

    type Wx_Wmo_Fields is record
       Lon          : Integer_32 := 0;
       Lat          : Integer_32 := 0;
       Month        : Unsigned_32 := 0;
       Day          : Unsigned_32 := 0;
       Hour         : Unsigned_32 := 0;
       Minute       : Unsigned_32 := 0;
       Course       : Unsigned_32 := 0;
       Speed        : Unsigned_32 := 0;
       Heading      : Unsigned_32 := 0;
       Pressure     : Unsigned_32 := 0;
       Press_Delta  : Unsigned_32 := 0;
       Press_Trend  : Unsigned_32 := 0;
       True_Wind_Dir : Unsigned_32 := 0;
       True_Wind_Speed : Unsigned_32 := 0;
       Rel_Wind_Dir : Unsigned_32 := 0;
       Rel_Wind_Speed : Unsigned_32 := 0;
       Max_Gust_Speed : Unsigned_32 := 0;
       Max_Gust_Dir : Unsigned_32 := 0;
       Air_Temp     : Unsigned_32 := 0;
       Humidity     : Unsigned_32 := 0;
       Sea_Temp     : Unsigned_32 := 0;
       Visibility   : Unsigned_32 := 0;
       Weather      : Unsigned_32 := 0;
       Past_Weather_1 : Unsigned_32 := 0;
       Past_Weather_2 : Unsigned_32 := 0;
       Total_Cloud  : Unsigned_32 := 0;
       Low_Cloud_Amount : Unsigned_32 := 0;
       Low_Cloud_Type : Unsigned_32 := 0;
       Mid_Cloud_Type : Unsigned_32 := 0;
       High_Cloud_Type : Unsigned_32 := 0;
       Cloud_Base   : Unsigned_32 := 0;
       Wave_Period  : Unsigned_32 := 0;
       Wave_Height  : Unsigned_32 := 0;
       Swell_Dir_1  : Unsigned_32 := 0;
       Swell_Period_1 : Unsigned_32 := 0;
       Swell_Height_1 : Unsigned_32 := 0;
       Swell_Dir_2  : Unsigned_32 := 0;
       Swell_Period_2 : Unsigned_32 := 0;
       Swell_Height_2 : Unsigned_32 := 0;
       Ice_Deposit  : Unsigned_32 := 0;
       Ice_Rate     : Unsigned_32 := 0;
       Ice_Cause    : Unsigned_32 := 0;
       Sea_Ice      : Unsigned_32 := 0;
       Ice_Type     : Unsigned_32 := 0;
       Ice_State    : Unsigned_32 := 0;
       Ice_Develop  : Unsigned_32 := 0;
       Ice_Bearing  : Unsigned_32 := 0;
    end record;

    type Sub6_Kind is
      (Sub6_None, Sub6_Dci, Sub6_Persons, Sub6_Clearance, Sub6_Berthing,
       Sub6_Eta, Sub6_Rta, Sub6_Persons200, Sub6_Aton, Sub6_Tidal,
       Sub6_Area, Sub6_Dci289, Sub6_Route, Sub6_Text, Sub6_Tidal289);

    type Addr_Detail (Kind : Sub6_Kind := Sub6_None) is record
       case Kind is
          when Sub6_None       => null;
          when Sub6_Dci        => Dci : Dci_Fields;
          when Sub6_Persons    => Persons : Persons_Fields;
          when Sub6_Clearance  => Clear : Clearance_Fields;
          when Sub6_Berthing   => Berth : Berthing_Fields;
          when Sub6_Eta        => Eta : Eta_Fields;
          when Sub6_Rta        => Rta : Rta_Fields;
          when Sub6_Persons200 => P200 : Persons200_Fields;
          when Sub6_Aton       => Aton : AtonMon_Fields;
          when Sub6_Tidal      => Tidal : Tidal_Fields;
          when Sub6_Area       => Area : Area_Fields;
          when Sub6_Dci289     => Dci289 : Dci289_Fields;
          when Sub6_Route      => Route : Route_Fields;
          when Sub6_Text       => Txt : Text6_Fields;
          when Sub6_Tidal289   => Tidal289 : Tidal_Fields;
       end case;
    end record;

    type Sub8_Kind is
      (Sub8_None, Sub8_Met, Sub8_Signal, Sub8_Met31, Sub8_Static200,
       Sub8_Emma, Sub8_Water, Sub8_Signal40, Sub8_ExtStatic, Sub8_Vts,
       Sub8_Weather, Sub8_WeatherWmo, Sub8_Area);

    type Bcast_Detail (Kind : Sub8_Kind := Sub8_None) is record
       case Kind is
          when Sub8_None      => null;
          when Sub8_Met       => Met : Met_Fields;
          when Sub8_Signal    => Sig : Signal_Fields;
          when Sub8_Met31     => Met31 : Met31_Fields;
          when Sub8_Static200 => St200 : Static200_Fields;
          when Sub8_Emma      => Emma : Emma_Fields;
          when Sub8_Water     => Water : Water_Fields;
          when Sub8_Signal40  => Sig40 : Signal40_Fields;
          when Sub8_ExtStatic => Ext : Ext_Static_Fields;
          when Sub8_Vts       => Vts : Vts_Fields;
          when Sub8_Weather   => Wx : Wx_Fields;
          when Sub8_WeatherWmo => WxWmo : Wx_Wmo_Fields;
          when Sub8_Area      => Area8 : Area_Fields;
       end case;
    end record;

    type Addr_Bin_Fields is record
       Seqno      : Unsigned_32 := 0;
       Dest       : Unsigned_32 := 0;
       Retransmit : Boolean := False;
       Dac        : Unsigned_32 := 0;
       Fid        : Unsigned_32 := 0;
       Data_Bits  : Natural range 0 .. 1008 := 0;
       Data       : Bin_Data_Buffer := [others => 0];
       Structured : Boolean := False;
       Detail     : Addr_Detail;
    end record;

    type Bcast_Fields is record
       Dac        : Unsigned_32 := 0;
       Fid        : Unsigned_32 := 0;
       Data_Bits  : Natural range 0 .. 1008 := 0;
       Data       : Bin_Data_Buffer := [others => 0];
       Structured : Boolean := False;
       Detail     : Bcast_Detail;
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
