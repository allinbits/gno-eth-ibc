// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { IGnoICS20ControlsTypes } from "../interfaces/IGnoICS20Controls.sol";
import { LeakyBucket } from "./LeakyBucket.sol";

/// @title The validity of a route's limits for one token (kind 4, `setLimits`), and its unit on gno.land
/// @notice A token's `shift` is the number of low-order decimal digits gno.land does not keep (ADR pr6375 §5.5): its
/// unit there is 10^shift of the token's base units, and a send of the token from Ethereum must be a whole number of
/// units, or gno.land would refuse the receive and the sender would be refunded after a round trip. gno.land's
/// governance realm fills the shift in from the denom's configuration on gno.land, so the two are the same. Limits
/// must let one unit through wherever they let anything through.
library TokenLimits {
    /// @notice The largest shift: one unit, 10^28 base units, stays within the route's 2^96 - 1 bound.
    uint8 internal constant MAX_SHIFT = 28;

    /// @notice The unit of a shift, in base units.
    function unit(uint8 shift) internal pure returns (uint256) {
        return 10 ** shift;
    }

    /// @notice Whether `l` is a valid setting for `token`:
    /// - a non-zero token, caps the buckets take, `sendMin <= sendMax` when `sendMax` is set (0 = no maximum);
    /// - a shift of at most `MAX_SHIFT`;
    /// - a receive maximum and a day cap that, when not 0 (which refuses every receive), are at least one unit, or no
    ///   voucher of the token could return from gno.land;
    /// - a send interval, `sendMin` to `sendMax` (no maximum: the route's 2^96 - 1), that holds a whole number of
    ///   units, or nothing could be sent.
    function valid(address token, IGnoICS20ControlsTypes.Limits memory l) internal pure returns (bool) {
        if (
            token == address(0) || l.dayCap > LeakyBucket.MAX_CAP || l.refundCap > LeakyBucket.MAX_CAP
                || (l.sendMax != 0 && l.sendMin > l.sendMax) || l.shift > MAX_SHIFT
        ) return false;
        uint256 u = unit(l.shift);
        if ((l.maxPerMessage != 0 && l.maxPerMessage < u) || (l.dayCap != 0 && l.dayCap < u)) return false;
        uint256 hi = l.sendMax == 0 || l.sendMax > type(uint96).max ? type(uint96).max : l.sendMax;
        uint256 lo = l.sendMin < u ? u : l.sendMin;
        return (hi / u) * u >= lo;
    }
}
