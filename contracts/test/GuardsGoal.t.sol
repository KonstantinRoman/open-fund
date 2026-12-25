//SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "./Base.t.sol";
import "../src/Goal.sol";

contract GuardsGoalTest is Base {

	function test_Deposit_RevertsAfterDeadline() public {
  	Goal g = _createGoal(alice, "Late");
    vm.warp(deadline + 1);

    vm.prank(bob);
    vm.expectRevert("Deadline passed");
    g.deposit{value: 0.1 ether}();
  }

	function test_Deposit_RevertsAfterCompleted() public {
    Goal g = _createGoal(alice, "Full");
    _deposit(g, bob, TARGET);

    vm.prank(bob);
    vm.expectRevert("Not active");
    g.deposit{value: 0.1 ether}();
  }

	function test_Deposit_RevertsOnZero() public {
    Goal g = _createGoal(alice, "Zero");

    vm.prank(bob);
    vm.expectRevert("Zero deposit");
    g.deposit{value: 0}();
  }

	function test_CreateGoal_RevertsWithPastDeadline() public {
    vm.prank(alice);
    vm.expectRevert("Deadline in past");
    factory.createGoal("Past", TARGET, block.timestamp - 1);
  }

	function test_CreateGoal_RevertsWithZeroTarget() public {
    vm.prank(alice);
    vm.expectRevert("Target must be > 0");
    factory.createGoal("ZeroTarget", 0, deadline);
  }

	function test_Withdraw_RevertsOnSecondWithdraw() public {
    Goal g = _createGoal(alice, "Closed");
    _deposit(g, bob, TARGET);
    vm.warp(deadline + 1);

    vm.prank(alice);
    g.withdraw();

    vm.prank(alice);
  	vm.expectRevert("Not completed");
    g.withdraw();
  }
}