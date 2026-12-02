// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {DeploySuite} from "rain-deploy-0.1.46/src/abstract/RainDeploySuitesBase.sol";
import {LibRainDeploy} from "rain-deploy-0.1.46/src/lib/LibRainDeploy.sol";
import {UnreleasableVersion} from "rain-deploy-0.1.46/src/lib/LibRainDeploySnapshot.sol";
import {ExtrospectDeploySuites} from "src/abstract/ExtrospectDeploySuites.sol";
import {LibReleasedSuites} from "src/lib/LibReleasedSuites.sol";

/// @title ExtrospectDeploySuitesNetworksTest
/// @notice Releases cut before `zerog` joined the roster are required only on
/// the networks they were deployed to; later releases keep the declaration's.
contract ExtrospectDeploySuitesNetworksTest is Test, ExtrospectDeploySuites {
    function externalReleasedBeforeZerog(string memory suite) external pure returns (bool) {
        return releasedBeforeZerog(suite);
    }

    /// Every release in the frozen record is at or before the cutoff, so a
    /// release cut after `zerog` joined fails here until the cutoff is
    /// reconsidered rather than being narrowed off 0G silently.
    function testEveryReleaseIsNarrowedOffZerog() external pure {
        DeploySuite[] memory released = narrowReleasedNetworks(LibReleasedSuites.releasedSuites());
        assertGt(released.length, 0);
        for (uint256 i = 0; i < released.length; i++) {
            string[] memory networks = released[i].networks;
            assertEq(networks.length, 9, released[i].suite);
            for (uint256 j = 0; j < networks.length; j++) {
                assertNotEq(networks[j], LibRainDeploy.ZEROG, released[i].suite);
            }
        }
    }

    /// The cutoff tag itself and every earlier tag are before `zerog`, ordered
    /// numerically per component rather than lexically.
    function testReleasedBeforeZerogOrdering() external view {
        assertTrue(this.externalReleasedBeforeZerog("extrospect@0_1_0"));
        assertTrue(this.externalReleasedBeforeZerog("extrospect@0_1_6"));
        assertFalse(this.externalReleasedBeforeZerog("extrospect@0_1_7"));
        assertFalse(this.externalReleasedBeforeZerog("extrospect@0_1_10"));
        assertFalse(this.externalReleasedBeforeZerog("extrospect@0_2_0"));
        assertFalse(this.externalReleasedBeforeZerog("extrospect@1_0_0"));
    }

    /// A key with no tag is a candidate, never narrowed.
    function testReleasedBeforeZerogUntagged() external view {
        assertFalse(this.externalReleasedBeforeZerog("extrospect"));
    }

    /// A tag that is not a strict `<major>_<minor>_<patch>` triple is refused.
    function testReleasedBeforeZerogRefusesNonTag() external {
        vm.expectRevert(abi.encodeWithSelector(UnreleasableVersion.selector, "0_1"));
        this.externalReleasedBeforeZerog("extrospect@0_1");
    }

    /// A release after the cutoff keeps the networks it was declared with.
    function testNarrowLeavesLaterReleases() external pure {
        DeploySuite[] memory released = new DeploySuite[](1);
        released[0].suite = "extrospect@0_1_7";
        released = narrowReleasedNetworks(released);
        assertEq(released[0].networks.length, 0);
    }
}
