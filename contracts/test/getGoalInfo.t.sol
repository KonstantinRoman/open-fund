//SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "./Base.t.sol";
import "../src/Goal.sol";

contract EffectiveStatusGoalTest is Base {
	function test_GetGoalInfo_ReturnsAllFields() public {
    Goal g = _createGoal(alice, "Info");
    _deposit(g, bob, TARGET); 

    (
      string memory title_,
      uint256 targetAmount_,
      uint256 currentAmount_,
      uint256 deadline_,
      address owner_,
      Goal.Status status_,
      Goal.EffectiveStatus eff_
    ) = g.getGoalInfo();

    assertEq(title_, "Info");
    assertEq(targetAmount_, TARGET);
    assertEq(currentAmount_, TARGET);
    assertEq(deadline_, deadline);
    assertEq(owner_, alice);
    assertEq(uint256(status_), uint256(Goal.Status.Completed));
    assertEq(uint256(eff_), uint256(Goal.EffectiveStatus.Reached));

    vm.warp(deadline + 1);
    assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Completed));
  }
}