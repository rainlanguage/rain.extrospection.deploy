// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

import {
    DeployCandidate,
    DeployDeclaration,
    DeployDependency,
    DeploySuite,
    RainDeploySuitesBase
} from "rain-deploy-0.1.46/src/abstract/RainDeploySuitesBase.sol";
import {
    CREATION_CODE as EXTROSPECT_CREATION_CODE_CANDIDATE,
    RUNTIME_CODE as EXTROSPECT_RUNTIME_CODE_CANDIDATE
} from "../generated/candidate/Extrospect.sol";
import {LibRainDeployDeclaration} from "rain-deploy-0.1.46/src/lib/LibRainDeployDeclaration.sol";
import {LibRainDeployZoltuMechanism} from "rain-deploy-0.1.46/src/lib/LibRainDeployZoltuMechanism.sol";
import {LibRainDeploy} from "rain-deploy-0.1.46/src/lib/LibRainDeploy.sol";
import {LibRainDeploySnapshot, UnreleasableVersion} from "rain-deploy-0.1.46/src/lib/LibRainDeploySnapshot.sol";
import {StdConstants} from "forge-std-1.17.0/src/StdConstants.sol";
import {LibExtrospectDeploy} from "../lib/LibExtrospectDeploy.sol";
import {LibReleasedSuites} from "../lib/LibReleasedSuites.sol";
import {Extrospect} from "../concrete/Extrospect.sol";

/// Thrown when a suite key has no source contract in this repo.
/// @param suite The suite key.
error NoSourceForSuite(string suite);

/// @title ExtrospectDeploySuites
/// @notice Everything this repo deploys, declared ONCE: the hand-written
/// `extrospect` candidate below, and the released side read from the
/// generated `LibReleasedSuites`, which `script/Build.sol` emits from the
/// frozen record, with each release cut before `zerog` joined the roster
/// required only on `networksBeforeZerog()`.
///
/// It lives in `src/` rather than `test/` because `.soldeerignore` excludes
/// `test/` from the published package, and in a deploy repo the deployment
/// process is the product.
abstract contract ExtrospectDeploySuites is RainDeploySuitesBase {
    /// @inheritdoc RainDeploySuitesBase
    function declaration() internal view override returns (DeployDeclaration memory) {
        DeployDeclaration memory declared;
        LibRainDeployDeclaration.extend(declared);
        LibRainDeployZoltuMechanism.extend(declared);
        LibRainDeployDeclaration.addReleased(declared, narrowReleasedNetworks(LibReleasedSuites.releasedSuites()));
        DeployCandidate[] memory candidates = new DeployCandidate[](1);
        candidates[0] = extrospectCandidate();
        LibRainDeployDeclaration.addCandidates(declared, candidates);
        declared.sourceCreationCode = extrospectSourceCreationCode;
        return declared;
    }

    /// The newest release cut before `zerog` joined the roster.
    string constant LAST_RELEASE_BEFORE_ZEROG = "0_1_6";

    /// The roster every release up to `LAST_RELEASE_BEFORE_ZEROG` was cut and
    /// deployed for. Frozen: those releases are not on 0G, so only the
    /// candidate and releases cut after `zerog` joined are required there.
    /// @return The network names.
    function networksBeforeZerog() internal pure returns (string[] memory) {
        string[] memory networks = new string[](9);
        networks[0] = LibRainDeploy.ARBITRUM_ONE;
        networks[1] = LibRainDeploy.BASE;
        networks[2] = LibRainDeploy.BASE_SEPOLIA;
        networks[3] = LibRainDeploy.BSC;
        networks[4] = LibRainDeploy.ETHEREUM;
        networks[5] = LibRainDeploy.FLARE;
        networks[6] = LibRainDeploy.HYPEREVM;
        networks[7] = LibRainDeploy.POLYGON;
        networks[8] = LibRainDeploy.ROBINHOOD;
        return networks;
    }

    /// Sets each release up to `LAST_RELEASE_BEFORE_ZEROG` to
    /// `networksBeforeZerog()`, leaving later releases to the declaration's
    /// networks.
    /// @param released The releases, mutated.
    /// @return `released`.
    function narrowReleasedNetworks(DeploySuite[] memory released) internal pure returns (DeploySuite[] memory) {
        for (uint256 i = 0; i < released.length; i++) {
            if (releasedBeforeZerog(released[i].suite)) {
                released[i].networks = networksBeforeZerog();
            }
        }
        return released;
    }

    /// Whether a suite key's tag is at or before `LAST_RELEASE_BEFORE_ZEROG`,
    /// ordered by `LibRainDeploySnapshot.tagPrecedes`. A key with no tag is
    /// not, and a tag that is not `isTag` is refused.
    /// @param suite The suite key.
    /// @return True if the release was cut before `zerog` joined the roster.
    function releasedBeforeZerog(string memory suite) internal pure returns (bool) {
        bytes memory key = bytes(suite);
        uint256 start = bytes(suiteKeyName(suite)).length + 1;
        if (start > key.length) {
            return false;
        }
        bytes memory tag = new bytes(key.length - start);
        for (uint256 i = 0; i < tag.length; i++) {
            tag[i] = key[start + i];
        }
        if (!LibRainDeploySnapshot.isTag(string(tag))) {
            revert UnreleasableVersion(string(tag));
        }
        return !LibRainDeploySnapshot.tagPrecedes(StdConstants.VM, LAST_RELEASE_BEFORE_ZEROG, string(tag));
    }

    /// The creation code of the contract `suite` names.
    /// @param suite The suite key.
    /// @return The creation code.
    function extrospectSourceCreationCode(string memory suite) internal pure returns (bytes memory) {
        if (keccak256(bytes(suite)) == keccak256("extrospect")) {
            return type(Extrospect).creationCode;
        }
        revert NoSourceForSuite(suite);
    }

    /// This repo's rolling `Extrospect` candidate. Named rather than reached
    /// by index into `declaration().candidates`, because `script/Build.sol` emits the
    /// released-suites lib from THIS candidate specifically, and naming it
    /// keeps the suite key, the artifact path and the dependency list spelled
    /// once.
    ///
    /// `Extrospect` reads nothing and calls nothing at construction, so it has
    /// no dependency that must already be on chain.
    /// @return The candidate.
    function extrospectCandidate() internal pure returns (DeployCandidate memory) {
        return DeployCandidate({
            snapshot: DeploySuite({
                suite: "extrospect",
                creationCode: EXTROSPECT_CREATION_CODE_CANDIDATE,
                storedDeployedAddress: LibExtrospectDeploy.EXTROSPECT_DEPLOYED_ADDRESS,
                storedBytecodeHash: LibExtrospectDeploy.EXTROSPECT_DEPLOYED_CODEHASH,
                storedRuntimeCode: EXTROSPECT_RUNTIME_CODE_CANDIDATE,
                artifactPath: "src/concrete/Extrospect.sol:Extrospect",
                dependencies: new DeployDependency[](0),
                mechanismData: LibRainDeployZoltuMechanism.mechanismData(),
                networks: new string[](0),
                describedByMeta: ""
            }),
            unanchorableReason: ""
        });
    }
}
