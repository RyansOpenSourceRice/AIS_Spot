--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Root package: shared scalar types and error model for the AIS decoder.
--  No exceptions on the API path; every fallible operation reports
--  Error_Kind instead of raising.

pragma SPARK_Mode (On);

package Ais_Spot is

   type Error_Kind is
     (None,
      Truncated,      --  short buffer: more bits are needed
      Bad_Char,       --  illegal 6-bit armor character
      Bad_Checksum,   --  NMEA XOR checksum mismatch
      Bad_Sentence,   --  NMEA framing malformed
      Bad_Reassembly, --  multi-sentence group mismatch
      Bad_Length,     --  message length not per M.1371 for its type
      Unsupported);   --  message id outside 1 .. 27

   subtype Msg_Id_Type is Natural range 1 .. 27;

   --  MMSI upper bound (9 decimal digits); values above this in a
   --  30-bit field are rejected by callers that need a real MMSI.
   Max_MMSI : constant := 999_999_999;

end Ais_Spot;
