// SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "./Base.t.sol";
import "../src/Goal.sol";

contract SuccesFlowGoalTest is Base{
	function test_Deposit_AccumulatesAndMarksCompleted() public {
		Goal g = _createGoal(alice, "Succes");

		_deposit(g, bob , 0.6 ether);
		assertEq(g.currentAmount(), 0.6 ether);
		assertEq(_status(g), uint256(Goal.Status.Active));

		_deposit(g, alice, 0.4 ether);
		assertEq(g.currentAmount(), TARGET);
		assertEq(_status(g), uint256(Goal.Status.Completed));
	}

	function test_Withdraw_RevertsBeforeDeadline() public {
		Goal g = _createGoal(alice, "Locked");
		_deposit(g, bob ,TARGET);
		vm.warp(deadline + 1);

		vm.prank(bob);
		vm.expectRevert("Not owner");
		g.withdraw();
	}
	
	function test_Withdraw_SucceedsAfterDeadline() public {
    Goal g = _createGoal(alice, "Win");
    _deposit(g, bob, TARGET);

    vm.warp(deadline + 1);

    uint256 balBefore = alice.balance;
    vm.prank(alice);
    g.withdraw();

    assertEq(_status(g), uint256(Goal.Status.Closed));
    assertEq(g.currentAmount(), 0);
    assertEq(address(g).balance, 0);
    assertEq(alice.balance, balBefore + TARGET);
  }

	function test_Withdraw_RevertsForNonOwner() public{
		Goal g = _createGoal(alice, "OwnerOnly");
		_deposit(g,bob,TARGET);
		vm.warp(deadline + 1);

		vm.prank(bob);
		vm.expectRevert('Not Owner');
		g.withdraw();
	}

	function test_Withdraw_RevertsIfNotComleted() public {
		Goal g = _createGoal(alice, "OwnerOnly");
		_deposit(g,bob,0.1 ether);
		vm.warp(deadline + 1);

		vm.prank(alice);
		vm.expectRevert('Not Completed');
		g.withdraw();
	}

	



	
}


