//SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "./Base.t.sol";
import "../src/Goal.sol";

contract EffectiveStatusGoalTest is Base {

	function test_EffectiveStatus_Active() public {
    Goal g = _createGoal(alice, "Active");
    assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Active));
  }

	function test_EffectiveStatus_FailedAfterDeadlineIfNotCompleted() public {
    Goal g = _createGoal(alice, "Stale");
    _deposit(g, bob, 0.5 ether);
    vm.warp(deadline + 1);

    
    assertEq(_status(g), uint256(Goal.Status.Active));
    assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Failed));
  }

	function test_EffectiveStatus_ReachedBeforeDeadlineAfterCompleted() public {
    Goal g = _createGoal(alice, "Reached");
    _deposit(g, bob, TARGET); 

    assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Reached));
  }

	function test_EffectiveStatus_CompletedAfterDeadline() public {
    Goal g = _createGoal(alice, "Done");
    _deposit(g, bob, TARGET);
    vm.warp(deadline + 1);

    assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Completed));
  }

	function test_EffectiveStatus_ClosedAfterWithdraw() public {
    Goal g = _createGoal(alice, "Closed");
    _deposit(g, bob, TARGET);
    vm.warp(deadline + 1);

    vm.prank(alice);
    g.withdraw();

    assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Closed));
  }

}
